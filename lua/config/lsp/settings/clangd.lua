return {
  capabilities = {
    offsetEncoding = "utf-8",
  },
  -- clangd asks matching compilers of the compilation database for their target and system include folders,
  -- which CMake does not write into it (needed for cross compilers like arm-none-eabi-gcc). Only folders that
  -- only root can write, so a cloned repository cannot make clangd run its own programs.
  cmd = { "clangd", "--query-driver=/opt/**/*gcc*,/opt/**/*g++*,/usr/bin/*gcc*,/usr/bin/*g++*" },
}
