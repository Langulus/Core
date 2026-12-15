include(FetchContent)

if(NOT COMMAND fetch_langulus_module)
# Utility for fetching langulus libraries using FetchContent                  
function(fetch_langulus_module NAME GIT_TAG TAG)
   if(NOT TARGET "Langulus${NAME}")
      if (LANGULUS)
         message(FATAL_ERROR "[LANGULUS] You can't fetch Langulus${NAME}, because this build \
         indicates LANGULUS is being build along your project. The library you're \
         trying to fetch should already be available locally.")
      endif()

      if(NOT DEFINED LANGULUS_EXTERNAL_DIRECTORY)
         set(LANGULUS_EXTERNAL_DIRECTORY "${CMAKE_SOURCE_DIR}/external" CACHE PATH
               "Place where external dependencies will be downloaded")
         message(STATUS "[LANGULUS] LANGULUS_EXTERNAL_DIRECTORY not defined, using default: ${LANGULUS_EXTERNAL_DIRECTORY}")
      endif()

      # Completely avoid downloading or updating anything, once the appropriate  
      # folder exists                                                            
      string(TOUPPER Langulus${NAME} UPPERCASE_NAME)
      if (EXISTS "${LANGULUS_EXTERNAL_DIRECTORY}/Langulus${NAME}-src")
         set(FETCHCONTENT_SOURCE_DIR_${UPPERCASE_NAME} "${LANGULUS_EXTERNAL_DIRECTORY}/Langulus${NAME}-src" CACHE INTERNAL "" FORCE)
         message(STATUS "[LANGULUS] Reusing the cached external library Langulus${NAME}")
         message(STATUS "[LANGULUS] (delete ${LANGULUS_EXTERNAL_DIRECTORY}/Langulus${NAME}-src manually if you want to redownload)")
      else()
         unset(FETCHCONTENT_SOURCE_DIR_${UPPERCASE_NAME} CACHE)
         message(STATUS "[LANGULUS] Freshly downloading external library Langulus${NAME} from https://github.com/Langulus/${NAME}.git")
      endif()

      FetchContent_Declare(
         Langulus${NAME}
         GIT_REPOSITORY  https://github.com/Langulus/${NAME}.git
         GIT_TAG         ${TAG}
         SOURCE_DIR      "${LANGULUS_EXTERNAL_DIRECTORY}/Langulus${NAME}-src"
         SUBBUILD_DIR    "${CMAKE_BINARY_DIR}/external/Langulus${NAME}-subbuild"
         ${ARGN}
      )
      FetchContent_MakeAvailable(Langulus${NAME})
   endif()
endfunction()
endif()

if(NOT COMMAND fetch_external_module)
# Utility for fetching external libraries using FetchContent                  
function(fetch_external_module NAME GIT_REPOSITORY REPO GIT_TAG TAG)
    if(NOT DEFINED LANGULUS_EXTERNAL_DIRECTORY)
        set(LANGULUS_EXTERNAL_DIRECTORY "${CMAKE_SOURCE_DIR}/external" CACHE PATH
            "Place where external dependencies will be downloaded")
        message(STATUS "[LANGULUS] LANGULUS_EXTERNAL_DIRECTORY not defined, using default: ${LANGULUS_EXTERNAL_DIRECTORY}")
    endif()

   # Completely avoid downloading or updating anything, once the appropriate  
   # folder exists                                                            
   string(TOUPPER ${NAME} UPPERCASE_NAME)
   if (EXISTS "${LANGULUS_EXTERNAL_DIRECTORY}/${NAME}-src")
      set(FETCHCONTENT_SOURCE_DIR_${UPPERCASE_NAME} "${LANGULUS_EXTERNAL_DIRECTORY}/${NAME}-src" CACHE INTERNAL "" FORCE)
      message(STATUS "[LANGULUS] Reusing the cached external library ${NAME}")
      message(STATUS "[LANGULUS] (delete ${LANGULUS_EXTERNAL_DIRECTORY}/${NAME}-src manually if you want to redownload)")
   else()
      unset(FETCHCONTENT_SOURCE_DIR_${UPPERCASE_NAME} CACHE)
      message(STATUS "[LANGULUS] Freshly downloading external library ${NAME} from ${REPO} ...")
   endif()

   FetchContent_Declare(
      ${NAME}
      GIT_REPOSITORY  ${REPO}
      GIT_TAG         ${TAG}
      SOURCE_DIR      "${LANGULUS_EXTERNAL_DIRECTORY}/${NAME}-src"
      SUBBUILD_DIR    "${CMAKE_BINARY_DIR}/external/${NAME}-subbuild"
      ${ARGN}
      EXCLUDE_FROM_ALL
   )
   FetchContent_MakeAvailable(${NAME})

   string(TOLOWER ${NAME} LOWERCASE_NAME)
   set(${NAME}_SOURCE_DIR "${${LOWERCASE_NAME}_SOURCE_DIR}" CACHE INTERNAL "${NAME} source directory")
   set(${NAME}_BINARY_DIR "${${LOWERCASE_NAME}_BINARY_DIR}" CACHE INTERNAL "${NAME} binary directory")
endfunction()
endif()

if(NOT COMMAND langulus_enable_ipo)
function(langulus_enable_ipo NAME)
   if(LANGULUS_OPTION_IPO)
      get_target_property(imported ${NAME} IMPORTED)
      if(imported)
         message(FATAL_ERROR "[LANGULUS] IPO cannot be enabled on prebuilt target ${NAME}")
      endif()
      set_target_properties(${NAME} PROPERTIES
         INTERPROCEDURAL_OPTIMIZATION_RELEASE ON
         INTERPROCEDURAL_OPTIMIZATION_RELWITHDEBINFO ON
      )
   endif()
endfunction()
endif()

if(NOT COMMAND add_langulus_library)
# Create a library dependent on build configuration                           
function(add_langulus_library NAME)
   set(oneValueArgs TYPE)
   set(multiValueArgs SOURCES LIBRARIES DEPENDENCIES EMSCRIPTEN_COMPILE_FLAGS EMSCRIPTEN_LINK_FLAGS)
   cmake_parse_arguments(PARSE_ARGV 1 arg "" "${oneValueArgs}" "${multiValueArgs}")

   if (NOT arg_TYPE)
      set(arg_TYPE "${LANGULUS_LIBRARY_TYPE}")
   endif()
   if (NOT arg_TYPE STREQUAL "STATIC" AND NOT arg_TYPE STREQUAL "SHARED")
      message(FATAL_ERROR "[LANGULUS] Unsupported library type: ${arg_TYPE}")
   endif()

   if (EMSCRIPTEN AND arg_TYPE STREQUAL "SHARED")
      # When building for emscripten, we "fake" a shared library by           
      # creating an executable with exports and no entry point                
      # This "fake" shared library has to be linked in a specific way         
      # only from wasm MAIN_MODULEs, so that both LangulusCore                
      # interface is inherited, and the shared library is loaded in           
      # at startup. Here's an example:                                        
      #	target_link_libraries(LangulusLoggerTest PRIVATE                     
      #		$<TARGET_FILE:LangulusLogger> LangulusLogger                      
      #		^ 							  ^                                          
      #		+- Links the *.wasm file      +- Inherits interface               
      # https://github.com/emscripten-core/emscripten/issues/17804            
      add_executable(${NAME} ${arg_SOURCES})
      set_target_properties(${NAME} PROPERTIES
         ENABLE_EXPORTS ON
         COMPILE_FLAGS  "-sSIDE_MODULE --no-entry -fPIC ${arg_EMSCRIPTEN_COMPILE_FLAGS}"
         LINK_FLAGS     "-sSIDE_MODULE -sWASM=1 --no-entry -fPIC ${arg_EMSCRIPTEN_LINK_FLAGS}"
         SUFFIX		   ".wasm"
      )

      # When building for emscripten, our shared libraries are "fake"         
      # and have to be linked in a specific way from wasm MAIN_MODULEs        
      # - once by using the *.wasm file, and once by using the shared         
      # library target.                                                       
      # Any *.so files on the other hand must be packed in a *.data           
      # file by using --preload-file with all the required mods, like         
      # so: ${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/LangulusMod*.so                 
      foreach(ITEM ${arg_LIBRARIES})
         if(TARGET ${ITEM})
            get_target_property(target_type ${ITEM} TYPE)
            get_target_property(target_suffix ${ITEM} SUFFIX)
         else()
            set(target_type "")
            set(target_suffix "")
         endif()
         if (target_type STREQUAL "SHARED_LIBRARY" OR
             (target_type STREQUAL "EXECUTABLE" AND target_suffix STREQUAL ".wasm"))
            target_link_libraries(${NAME} PRIVATE $<TARGET_FILE:${ITEM}> ${ITEM})
         else()
            target_link_libraries(${NAME} PRIVATE ${ITEM})
         endif ()
      endforeach()
   else()
      add_library(${NAME} ${arg_TYPE} ${arg_SOURCES})
      target_link_libraries(${NAME} PRIVATE ${arg_LIBRARIES})
   endif()

   langulus_enable_ipo(${NAME})
      
   foreach(ITEM ${arg_DEPENDENCIES})
      if (TARGET ${ITEM})
         add_dependencies(${NAME} ${ITEM})
      endif()
   endforeach()
endfunction()
endif()

if(NOT COMMAND add_langulus_component)
function(add_langulus_component NAME)
   set(options EMPTY)
   set(multiValueArgs SOURCES INCLUDE_DIRECTORIES COMPONENTS INTERFACES LIBRARIES DEFINITIONS)
   cmake_parse_arguments(PARSE_ARGV 1 arg "${options}" "" "${multiValueArgs}")

   if(arg_EMPTY)
      list(APPEND arg_SOURCES "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/LangulusEmpty.cpp")
   endif()

   add_library(${NAME}Headers INTERFACE)
   target_include_directories(${NAME}Headers INTERFACE ${arg_INCLUDE_DIRECTORIES})
   target_compile_definitions(${NAME}Headers INTERFACE ${arg_DEFINITIONS})
   target_link_libraries(${NAME}Headers INTERFACE ${arg_INTERFACES} ${arg_LIBRARIES})

   set(archives)
   foreach(component IN LISTS arg_COMPONENTS)
      if(NOT TARGET ${component}Static OR NOT TARGET ${component}Headers)
         message(FATAL_ERROR "[LANGULUS] Missing static dependency ${component} for ${NAME}")
      endif()
      target_link_libraries(${NAME}Headers INTERFACE ${component}Headers)
      list(APPEND archives ${component}Static)
      get_target_property(transitive ${component}Static LANGULUS_COMPONENT_ARCHIVES)
      if(transitive)
         list(APPEND archives ${transitive})
      endif()
   endforeach()
   list(REMOVE_DUPLICATES archives)

   if(LANGULUS_OPTION_SHARED_LIBRARIES)
      set(static_target ${NAME}Static)
   else()
      set(static_target ${NAME})
   endif()
   add_langulus_library(${static_target} TYPE STATIC SOURCES ${arg_SOURCES})
   target_compile_definitions(${static_target} PRIVATE LANGULUS_EXPORT_ALL INTERFACE LANGULUS_STATIC)
   target_link_libraries(${static_target} PUBLIC ${NAME}Headers)
   foreach(component IN LISTS arg_COMPONENTS)
      target_link_libraries(${static_target} PRIVATE ${component}Static)
   endforeach()
   set_property(TARGET ${static_target} PROPERTY LANGULUS_COMPONENT_ARCHIVES "${archives}")

   if(LANGULUS_OPTION_SHARED_LIBRARIES)
      add_langulus_library(${NAME} TYPE SHARED SOURCES ${arg_SOURCES})
      target_compile_definitions(${NAME} PRIVATE LANGULUS_EXPORT_ALL)
      target_link_libraries(${NAME} PUBLIC ${NAME}Headers)
      foreach(archive IN LISTS archives)
         target_link_libraries(${NAME} PRIVATE "$<LINK_LIBRARY:WHOLE_ARCHIVE,${archive}>")
         set_property(TARGET ${NAME} APPEND PROPERTY LINK_LIBRARY_OVERRIDE "WHOLE_ARCHIVE,${archive}")
      endforeach()
   else()
      add_library(${NAME}Static ALIAS ${NAME})
   endif()
endfunction()
endif()

if(NOT COMMAND add_langulus_mod)
# Create a shared module library												
function(add_langulus_mod NAME)
   if (EMSCRIPTEN)
      # When building for emscripten, we "fake" a shared library by	
      # creating an executable with exports and no entry point		
      # This "fake" shared library has to be linked in a specific way	
      # only from wasm MAIN_MODULEs, so that both LangulusCore		
      # interface is inherited, and the shared library is loaded in	
      # at startup (mainly used in mod tests). You don't have to link 
      # a mod at all, if you plan on dlopen-ing it at runtime. 		
      # All Langulus symbols will be dangling until you do that,		
      # hence the additional -sERROR_ON_UNDEFINED_SYMBOLS=0			
      add_executable(${NAME} ${ARGN})
      set_property(TARGET ${NAME} APPEND PROPERTY
         COMPILE_FLAGS "-sSIDE_MODULE --no-entry -fPIC")
      set_property(TARGET ${NAME} APPEND PROPERTY
         LINK_FLAGS "-sSIDE_MODULE -sWASM=1 --no-entry -fPIC -sERROR_ON_UNDEFINED_SYMBOLS=0")
      set_target_properties(${NAME} PROPERTIES
         ENABLE_EXPORTS ON
         SUFFIX ".so"
      )
   else()
      add_library(${NAME} SHARED ${ARGN})
   endif()

   # Lack of $<TARGET_FILE:Langulus> is INTENTIONAL					
   # - we wouldn't want a mod to load any base framework symbols		
   target_link_libraries(${NAME} PRIVATE Langulus)
endfunction()
endif()

if(NOT COMMAND add_langulus_app)
# Create an executable															
function(add_langulus_app NAME)
   set(multiValueArgs SOURCES LIBRARIES DEPENDENCIES EMSCRIPTEN_COMPILE_FLAGS EMSCRIPTEN_LINK_FLAGS)
   cmake_parse_arguments(PARSE_ARGV 0 arg "" "" "${multiValueArgs}")
   add_executable(${NAME} ${arg_SOURCES})

   if (EMSCRIPTEN)
      # Pack all dependencies into a *.data file                              
      foreach(ITEM ${arg_DEPENDENCIES})
         string(APPEND arg_EMSCRIPTEN_LINK_FLAGS
            " --preload-file ${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/${ITEM}.so@${ITEM}.so")
      endforeach()

      # attention: -fwasm-exception are currently supported in several
      # major web browsers, but may not be supported in all			
      # WebAssembly engines yet. Also -sASYNCIFY isn't compatible!	
      set_target_properties(${NAME} PROPERTIES
         COMPILE_FLAGS  "-sMAIN_MODULE -fwasm-exceptions ${arg_EMSCRIPTEN_COMPILE_FLAGS}"
         LINK_FLAGS     "-sMAIN_MODULE -sWASM=1 --emrun -sALLOW_MEMORY_GROWTH -fwasm-exceptions ${arg_EMSCRIPTEN_LINK_FLAGS}"
         SUFFIX         ".html"
      )

      # When building for emscripten, our shared libraries are "fake"         
      # and have to be linked in a specific way from wasm MAIN_MODULEs        
      # - once by using the *.wasm file, and once by using the shared         
      # library target.                                                       
      # Any *.so files on the other hand must be packed in a *.data           
      # file by using --preload-file with all the required mods, like         
      # so: ${CMAKE_RUNTIME_OUTPUT_DIRECTORY}/LangulusMod*.so                 
      foreach(ITEM ${arg_LIBRARIES})
         if(TARGET ${ITEM})
            get_target_property(target_type ${ITEM} TYPE)
            get_target_property(target_suffix ${ITEM} SUFFIX)
         else()
            set(target_type "")
            set(target_suffix "")
         endif()
         if (target_type STREQUAL "SHARED_LIBRARY" OR
             (target_type STREQUAL "EXECUTABLE" AND target_suffix STREQUAL ".wasm"))
            target_link_libraries(${NAME} PRIVATE $<TARGET_FILE:${ITEM}> ${ITEM})
         else()
            target_link_libraries(${NAME} PRIVATE ${ITEM})
         endif ()
      endforeach()
   else()
      target_link_libraries(${NAME} PRIVATE ${arg_LIBRARIES})
   endif()

   foreach(ITEM ${arg_DEPENDENCIES})
      if (TARGET ${ITEM})
         add_dependencies(${NAME} ${ITEM})
      endif()
   endforeach()
endfunction()
endif()

if(NOT COMMAND add_langulus_test)
# Create a test executable if tests are enabled                               
function(add_langulus_test NAME)
   # Don't fetch langulus libraries if we're building the framework	
   if (NOT LANGULUS)
      fetch_langulus_module(Testing GIT_TAG wip)
   endif()

   set(multiValueArgs SOURCES LIBRARIES DEPENDENCIES EMSCRIPTEN_COMPILE_FLAGS EMSCRIPTEN_LINK_FLAGS)
   cmake_parse_arguments(PARSE_ARGV 1 arg "" "" "${multiValueArgs}")
   set(test_libraries)
   set(uses_framework FALSE)
   foreach(library IN LISTS arg_LIBRARIES)
      if(library STREQUAL "Langulus")
         set(uses_framework TRUE)
         list(APPEND test_libraries "${library}")
      elseif(TARGET ${library}Static)
         list(APPEND test_libraries "${library}Static")
      else()
         list(APPEND test_libraries "${library}")
      endif()
   endforeach()

   add_langulus_app(${NAME}
      SOURCES ${arg_SOURCES}
      LIBRARIES ${test_libraries}
      DEPENDENCIES ${arg_DEPENDENCIES}
      EMSCRIPTEN_COMPILE_FLAGS ${arg_EMSCRIPTEN_COMPILE_FLAGS}
      EMSCRIPTEN_LINK_FLAGS ${arg_EMSCRIPTEN_LINK_FLAGS}
   )
   target_link_libraries(${NAME} PRIVATE LangulusTesting)
   if(NOT uses_framework)
      target_link_libraries(${NAME} PRIVATE LangulusPercistStatic)
   endif()
   add_test(
      NAME              ${NAME}
      COMMAND           ${NAME}
      WORKING_DIRECTORY ${CMAKE_RUNTIME_OUTPUT_DIRECTORY}
   )
   message(STATUS "[LANGULUS] Test added: ${NAME}")
endfunction()
endif()
