const std = @import("std");
const wl = @import("wl");

var compositor: ?*wl.wl_compositor = null;
var shm: ?*wl.wl_shm = null;

fn registryGlobal(_: ?*anyopaque, reg: ?*wl.wl_registry, id: u32, intf: [*c]const u8, version: u32) callconv(.c) void {
    const name = std.mem.span(intf);
    std.debug.print("发现全局接口: {s} (v{d})\n", .{ name, version });

    if (std.mem.eql(u8, name, "wl_compositor")) {
        compositor = @ptrCast(wl.wl_registry_bind(reg, id, &wl.wl_compositor_interface, 1));
    } else if (std.mem.eql(u8, name, "wl_shm")) {
        shm = @ptrCast(wl.wl_registry_bind(reg, id, &wl.wl_shm_interface, 1));
    }
}

const reg_listener = wl.wl_registry_listener{
    .global = registryGlobal,
    .global_remove = null,
};

pub fn main() !void {
    // 1. 连接 Wayland 合成器
    const display = wl.wl_display_connect(null) orelse return error.ConnectFailed;
    defer wl.wl_display_disconnect(display);

    // 2. 获取并遍历核心全局接口
    const registry = wl.wl_display_get_registry(display) orelse return error.RegistryFailed;
    defer wl.wl_registry_destroy(registry);

    _ = wl.wl_registry_add_listener(registry, &reg_listener, null);
    _ = wl.wl_display_roundtrip(display);

    const comp = compositor orelse return error.NoCompositor;
    const shm_obj = shm orelse return error.NoShm;
    defer wl.wl_compositor_destroy(comp);
    defer wl.wl_shm_destroy(shm_obj);

    // 3. 创建核心 wl_surface
    const surface = wl.wl_compositor_create_surface(comp) orelse return error.SurfaceFailed;
    defer wl.wl_surface_destroy(surface);

    // 4. 分配 200x200 共享内存像素 (XRGB8888)
    const width = 200;
    const height = 200;
    const size = width * height * 4;
    const fd = try std.posix.memfd_create("wl-shm", 0);
    defer _ = std.c.close(fd);

    if (std.c.ftruncate(fd, size) != 0) return error.FtruncateFailed;

    const pixels = try std.posix.mmap(null, size, .{ .READ = true, .WRITE = true }, .{ .TYPE = .SHARED }, fd, 0);
    defer std.posix.munmap(pixels);
    @memset(std.mem.bytesAsSlice(u32, pixels), 0xFF00AAFF);

    // 5. 创建 SHM Pool 与 Buffer 并提交给 Surface
    const pool = wl.wl_shm_create_pool(shm_obj, fd, size) orelse return error.PoolFailed;
    defer wl.wl_shm_pool_destroy(pool);

    const buffer = wl.wl_shm_pool_create_buffer(pool, 0, width, height, width * 4, wl.WL_SHM_FORMAT_XRGB8888) orelse return error.BufferFailed;
    defer wl.wl_buffer_destroy(buffer);

    wl.wl_surface_attach(surface, buffer, 0, 0);
    wl.wl_surface_commit(surface);

    // 6. 同步一次请求队列确保无协议错误
    _ = wl.wl_display_roundtrip(display);
    std.debug.print("成功完成纯 wayland-client 缓冲提交！\n", .{});
}
