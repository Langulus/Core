# Langulus::Core
`Langulus::Core` is the header-only C++26 foundation used by
[Langulus](https://github.com/Langulus) libraries and plug-ins. Its
`LangulusCore` CMake `INTERFACE` target provides shared
[build options](https://github.com/Langulus/Core/wiki/CMake-Options) and compiler
flags. Its headers provide platform and compiler detection, basic utilities,
and the framework's base exception type.

Most type-navigation utilities and compile-time concepts now live in
[Langulus::CT](https://github.com/Langulus/CT). Link `LangulusCT` to use them;
it supplies `LangulusCore` transitively.

# Standalone use
You can use Core without downloading the entire Langulus framework. Use CMake
3.30 or newer and a compiler with C++26 mode. Langulus is tested primarily
with Clang 21 and GCC 15; on Windows, use ClangCL rather than native MSVC.

Add this to your `CMakeLists.txt`:

```cmake
include(FetchContent)
FetchContent_Declare(LangulusCore
    GIT_REPOSITORY https://github.com/Langulus/Core.git
    GIT_TAG        main
    EXCLUDE_FROM_ALL
)
FetchContent_MakeAvailable(LangulusCore)
```

The `wip` branch matches current Langulus development. For reproducible builds,
pin a compatible release tag or commit instead. Link your target to `LangulusCore`
to inherit its include directories, C++ standard, and compiler settings:

```cmake
target_link_libraries(YourLibrary PUBLIC LangulusCore)
```

Linking `LangulusCore` also enables standard C++ exception handling (`/EHsc`)
for MSVC-style C++ compilers, including ClangCL.

If you copy the headers instead, add Core's `include` directory to your include
path and configure C++26 mode, exception handling, and any non-default build
definitions yourself.

# Compiled components
Compiled Langulus components provide a static target with a `Static` suffix,
such as `LangulusRTTIStatic`. When `LANGULUS_OPTION_SHARED_LIBRARIES` is
enabled, the unsuffixed target is a shared library that bundles its declared
Langulus component archives. Other dependencies are not necessarily bundled.
When the option is disabled, the suffixed target aliases the unsuffixed static
target. Avoid loading shared bundles that embed the same component, since each
contains its own copy.
Set `LANGULUS_OPTION_IPO` to enable interprocedural optimization for these
libraries and their static dependencies in Release and RelWithDebInfo builds.

# Considerations
Langulus is still heavily under development, and is by nature highly experimental.
There could be numerous breaking changes, renames, design overhauls, etc. coming in the future.
Our design is led by practice - as more features are added to Langulus, more things will be requalified as 'common' and worthy of being moved to Langulus::Core.

# Community feedback
I would love feedback and suggestions, please feel free to join the [forum](https://github.com/Langulus/Core/discussions).
However it should be stated clearly, that Langulus is primarily a personal project that I've been developing for over 15 years, and is aiming primarily at satisfying my requirements.
As such, ideas and suggestions may not be necessarily implemented by [me](https://github.com/Epixu), unless I find them exceedingly useful.
If you really need me to add or improve something that isn't on my daily agenda, you should consider sponsoring me.
