macro(cppstudio_configure_linker project_name)
  set(cppstudio_USER_LINKER_OPTION
    "DEFAULT"
      CACHE STRING "Linker to be used")
    set(cppstudio_USER_LINKER_OPTION_VALUES "DEFAULT" "SYSTEM" "LLD" "GOLD" "BFD" "MOLD" "SOLD" "APPLE_CLASSIC" "MSVC")
  set_property(CACHE cppstudio_USER_LINKER_OPTION PROPERTY STRINGS ${cppstudio_USER_LINKER_OPTION_VALUES})
  list(
    FIND
    cppstudio_USER_LINKER_OPTION_VALUES
    ${cppstudio_USER_LINKER_OPTION}
    cppstudio_USER_LINKER_OPTION_INDEX)

  if(${cppstudio_USER_LINKER_OPTION_INDEX} EQUAL -1)
    message(
      STATUS
        "Using custom linker: '${cppstudio_USER_LINKER_OPTION}', explicitly supported entries are ${cppstudio_USER_LINKER_OPTION_VALUES}")
  endif()

  set_target_properties(${project_name} PROPERTIES LINKER_TYPE "${cppstudio_USER_LINKER_OPTION}")
endmacro()
