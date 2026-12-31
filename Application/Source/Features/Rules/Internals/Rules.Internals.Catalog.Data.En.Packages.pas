/// <summary>Regeln des Teils Packages aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Packages;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Packages, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnPackages: array[0..871] of string = (
    '{',
    '      "id": "implicit-package-import",',
    '      "name": "Implicit package import",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "In a package (.dpk) a unit from contains uses a unit that is neither in contains nor provided by a package in requires. The compiler pulls it in implicitly (W1033), which later c' +
    'auses duplicate units when another package also contains it. The quick fix adds the unit to contains.",',
    '      "bad": "package Werkzeuge;\nrequires rtl;\ncontains\n  uHaupt in ''uHaupt.pas'';  // uHaupt uses uMathe\nend.",',
    '      "good": "package Werkzeuge;\nrequires rtl;\ncontains\n  uHaupt in ''uHaupt.pas'',\n  uMathe in ''uMathe.pas'';\nend.",',
    '      "compilerCodes": [',
    '        "W1033"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-files-out-of-sync",',
    '      "name": "Project files out of sync",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "The .dpr or .dpk and the .dproj next to it describe the same project twice and differ: an entry X in ''X.pas'' without DCCReference, a DCCReference to a .pas that is not listed (or' +
    ' whose file does not exist), a different form ({frmX} against <Form>), a MainSource naming another file, or in packages requires and the DCCReference to .dcp files differ. Then the Project Manager sho' +
    'ws something else than the compiler builds, and MSBuild builds differently from the IDE. Paths are compared normalized (slashes, case, relative to the project file); a DCCReference with Condition only' +
    ' counts when the condition holds for the default configuration and platform. Reported in the .dpr or .dpk at the entry, otherwise at the project name with the line of the .dproj. Quick fixes: add the ' +
    'DCCReference to the .dproj or align its form, add the entry to the .dpr, add the .dcp reference for a package from requires. Silent without .dproj.",',
    '      "bad": "// Kasse.dpr\nuses\n  Haupt in ''Haupt.pas'' {frmHaupt},\n  Kunden in ''Kunden.pas'';  // no DCCReference for Kunden.pas\n\n// Kasse.dproj\n<DCCReference Include=\"Haupt.pas\"><Form>frmHaupt' +
    '</Form></DCCReference>",',
    '      "good": "// Kasse.dpr\nuses\n  Haupt in ''Haupt.pas'' {frmHaupt},\n  Kunden in ''Kunden.pas'';\n\n// Kasse.dproj\n<DCCReference Include=\"Haupt.pas\"><Form>frmHaupt</Form></DCCReference>\n<DCCRefere' +
    'nce Include=\"Kunden.pas\"/>",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "search-path-invalid",',
    '      "name": "Invalid search path",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "An entry of DCC_UnitSearchPath, DCC_IncludePath, DCC_ResourcePath or DCC_ObjPath in the .dproj appears twice or points to a folder that does not exist. Duplicate paths slow down ' +
    'the build and hide which unit wins; dead paths stay behind after moves and make units go missing seemingly at random. Evaluated per configuration and platform with inheritance, as the DprojReader read' +
    's them: the same folder twice (normalized: slashes, case, trailing separator, relative or absolute), also across inheritance (Base and Debug both name it). Entries with an unresolved macro such as $(B' +
    'DS) without an installation, and the inherited value $(DCC_UnitSearchPath), do not count. Reported at the project name of the .dpr or .dpk with configuration, platform and path. Quick fix: remove the ' +
    'duplicate entries (the first one in the file stays) or the dead entry from the .dproj.",',
    '      "bad": "<PropertyGroup Condition=\"''$(Base)''!=''''\">\n  <DCC_UnitSearchPath>..\\Common;..\\Common\\;..\\Alt\\Lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>\n</PropertyGroup>",',
    '      "good": "<PropertyGroup Condition=\"''$(Base)''!=''''\">\n  <DCC_UnitSearchPath>..\\Common;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>\n</PropertyGroup>",',
    '      "options": [',
    '        {',
    '          "name": "paths",',
    '          "type": "string-list",',
    '          "default": [',
    '            "DCC_UnitSearchPath",',
    '            "DCC_IncludePath",',
    '            "DCC_ResourcePath",',
    '            "DCC_ObjPath"',
    '          ],',
    '          "description": "Path lists of the .dproj that are checked."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-unit-not-listed",',
    '      "name": "Project unit not listed",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A unit from the project folder is reached from the program via uses (interface or implementation, over any number of steps) but is listed neither in the .dpr (X in ''X.pas'') nor a' +
    's DCCReference in the .dproj. The compiler finds it only through the project folder or the search path; the Project Manager does not show it, IDE renaming and refactorings skip it, and moving the proj' +
    'ect breaks the build. Units outside the project folder (search paths, library paths, installation, packages) do not count. A unit listed in only one of the two files is reported by project-files-out-o' +
    'f-sync. Only for programs and libraries; in packages implicit-package-import reports it. Runs project-wide (--check, background check) once the project group is indexed, not while typing. Reported at ' +
    'the .dpr entry the chain starts from; the message names the chain (Haupt → Kunden.Daten). Quick fix: add the unit to the .dpr and the .dproj.",',
    '      "bad": "// Kasse.dpr (Haupt uses Kunden.Daten, Kunden.Daten.pas is in the project folder)\nuses\n  Vcl.Forms,\n  Haupt in ''Haupt.pas'' {frmHaupt};",',
    '      "good": "// Kasse.dpr\nuses\n  Vcl.Forms,\n  Haupt in ''Haupt.pas'' {frmHaupt},\n  Kunden.Daten in ''Kunden.Daten.pas'';\n\n// Kasse.dproj\n<DCCReference Include=\"Kunden.Daten.pas\"/>",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-unit-orphan",',
    '      "name": "Orphaned unit in the project folder",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "profiles": [',
    '        "strict"',
    '      ],',
    '      "description": "A .pas file below the project folder is not reached via uses from the program and is listed neither in the .dpr nor as DCCReference in the .dproj. Usually a leftover after a refa' +
    'ctoring or a forgotten file; sometimes intended (helper or third-party units), therefore off by default. With scope projectGroup files that another project of the group lists or reaches (for example t' +
    'he test project) do not count. Folders starting with __ (__history, __recovery) are skipped. Unlike unused-unit, which reports listed units nobody uses, this rule reports files that are not part of th' +
    'e project at all. Reported at the program name, one finding per file with its relative path. Runs project-wide (--check, background check) once the project group is indexed.",',
    '      "bad": "Kasse/\n  Kasse.dpr               // uses Haupt in ''Haupt.pas''\n  Haupt.pas\n  AlteDruckroutinen.pas    // not reached, not listed",',
    '      "good": "Kasse/\n  Kasse.dpr\n  Haupt.pas\n// AlteDruckroutinen.pas deleted, moved out of the project folder or added to ignore",',
    '      "options": [',
    '        {',
    '          "name": "scope",',
    '          "type": "string",',
    '          "default": "projectGroup",',
    '          "description": "Whether uses in other projects of the group count (projectGroup) or only the own project (project)."',
    '        },',
    '        {',
    '          "name": "ignore",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Globs relative to the project folder whose files are not reported, e.g. Fremd/**."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sbom-component-incomplete",',
    '      "name": "Library without version or license in the SBOM",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A library that the program includes, outside the project folders and the Delphi installation, has no version or no license in the software bill of materials (--sbom, get_sbom): n' +
    'either detected (version from the git tag or commit, license from LICENSE or COPYING by text comparison) nor entered under sbom.components in atlas.json. Without both the SBOM names the library withou' +
    't version or license, which a bill of materials for the EU Cyber Resilience Act and BSI TR-03183-2 must not leave open. Reported at the .dpr entry through which the program first reaches a unit of the' +
    ' library; the message names the library, its folder, the units used and the license found. Quick fix: Add to atlas.json creates an entry under sbom.components with the detected values; what is missing' +
    ' stays empty to fill in. Runs project-wide (--check, background check) once the project group is indexed, not while typing. Units of the project, the project group and the Delphi installation do not c' +
    'ount.",',
    '      "bad": "// Kasse.dpr: ZeosLib (C:\\\\Komponenten\\\\zeoslib) has no version, license found: LGPL-2.1 (COPYING)\nuses\n  ZDbcIntfs,\n  Haupt in ''Haupt.pas'' {frmHaupt};",',
    '      "good": "// atlas.json\n{\n  \"sbom\": {\n    \"components\": [\n      {\n        \"match\": \"C:\\\\\\\\Komponenten\\\\\\\\zeoslib\",\n        \"name\": \"ZeosLib\",\n        \"version\": \"7.3' +
    '.5\",\n        \"license\": \"LGPL-2.1-only\"\n      }\n    ]\n  }\n}",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "license-not-allowed",',
    '      "name": "Library with a license the project does not allow",',
    '      "category": "code-smell",',
    '      "severity": "error",',
    '      "group": "packages",',
    '      "description": "A library that the program includes has a license that sbom.licenses.deny in atlas.json (or settings.json) forbids, for example GPL-* in a closed program that is sold. The licens' +
    'e comes from the same bill of materials as --sbom (detected from LICENSE or COPYING, or entered under sbom.components). Patterns are SPDX ids with * at the end (GPL-*, case-insensitive). An expression' +
    ' with OR counts as allowed if one alternative does not fall under deny; with AND all parts must be allowed; an exception after WITH (Classpath-exception-2.0) does not lift the ban. Reported at the fir' +
    'st uses entry of each file of the project that includes a unit of the library (with several units the earliest), in the .dpr at its own entries. Suppress after a review with a reason (// lsp-ignore: l' +
    'icense-not-allowed -- reason). Silent in test projects, in files of the library itself, while typing and for libraries without a license (sbom-component-incomplete reports those). Atlas does not give ' +
    'legal advice.",',
    '      "bad": "uses\n  System.SysUtils, Vcl.Forms,\n  QuickChart.Core;  // QuickChart: GPL-3.0-only, sbom.licenses.deny: [\"GPL-*\"]",',
    '      "good": "uses\n  System.SysUtils, Vcl.Forms,\n  Spring.Collections;  // Apache-2.0",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "license-review",',
    '      "name": "Library with a license to review",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A library that the program includes has a license that sbom.licenses.review in atlas.json (or settings.json) lists for a review before shipping, for example LGPL-* or MPL-*. Delp' +
    'hi links the units statically into the exe: the LGPL then requires that users can relink the program with a changed version of the library (object files included), the MPL that changes to its files ar' +
    'e disclosed. Patterns and evaluation as for license-not-allowed (OR takes the mildest alternative, AND the strictest part). Reported at the first uses entry of each file of the project that includes a' +
    ' unit of the library, in the .dpr at its own entries. After the review suppress it with a reason (// lsp-ignore: license-review -- statically linked, object files are included). Silent in test project' +
    's, in files of the library itself, while typing and for libraries without a license. Atlas does not give legal advice.",',
    '      "bad": "uses\n  System.SysUtils, Vcl.Forms,\n  ZDbcIntfs;  // ZeosLib: LGPL-2.1-only, sbom.licenses.review: [\"LGPL-*\"]",',
    '      "good": "uses\n  System.SysUtils, Vcl.Forms,\n  ZDbcIntfs;  // lsp-ignore: license-review -- statically linked, object files are included",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-source-layout",',
    '      "name": "Project source not laid out as the IDE expects",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "profiles": [',
    '        "standard",',
    '        "strict"',
    '      ],',
    '      "description": "The .dpr compiles, but its layout is not what the IDE expects when it maintains the project source itself (adding units or forms, saving). Reported cases (option cases): name: th' +
    'e program or library name differs from the file name (the IDE renames it when saving; compared ignoring case, dots included as in Atlas.Tests; not reported if the file name is not a valid identifier, ' +
    'e.g. My-Tool.dpr). resource: {$R *.res} or another .res is missing (no version info and no icon). initialize: Application.Initialize is missing or comes after the first Application.CreateForm; only VC' +
    'L and FMX applications (Application.CreateForm or Vcl.Forms/FMX.Forms in uses), not libraries (DLLs with forms), console programs, services (Vcl.SvcMgr) or DUnitX runners. single-uses: a project entry' +
    ' X in ''…'' stands in a second uses clause, which the IDE does not maintain. absolute-path: the path behind in is absolute (C:\\…, \\\\server\\…), so the project breaks in another folder. path-case (off' +
    ' by default): the spelling in in ''…'' differs from the file on disk; the same under Windows, but not for Git, CI under Linux and case-sensitive tools. The two path cases also apply to contains of a .dp' +
    'k. Entries in inactive {$IFDEF} branches do not count. Units are not checked. Checked only project-wide, not while typing. Quick fixes: rename the project, add {$R *.res} before begin (safe), insert o' +
    'r move Application.Initialize before the first CreateForm, use the relative path (also in the DCCReference of the .dproj; not for another drive or a UNC path), take over the spelling of the file.",',
    '      "bad": "program Kasse;  // file: Kassensystem.dpr\nuses\n  Vcl.Forms,\n  Haupt in ''Haupt.pas'' {frmHaupt};\nbegin\n  Application.CreateForm(TfrmHaupt, frmHaupt);\n  Application.Initialize;\n  App' +
    'lication.Run;\nend.",',
    '      "good": "program Kassensystem;\nuses\n  Vcl.Forms,\n  Haupt in ''Haupt.pas'' {frmHaupt};\n{$R *.res}\nbegin\n  Application.Initialize;\n  Application.CreateForm(TfrmHaupt, frmHaupt);\n  Applicatio' +
    'n.Run;\nend.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "name",',
    '            "resource",',
    '            "initialize",',
    '            "single-uses",',
    '            "absolute-path"',
    '          ],',
    '          "description": "Checked cases: name, resource, initialize, single-uses, absolute-path, path-case."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-form-comment",',
    '      "name": "Form comment of a project entry missing or wrong",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "Behind X in ''X.pas'' the .dpr or .dpk names the form of the unit as a comment ({frmX}), for frames and data modules with the class ({fraX: TFrame}, {dmX: TDataModule}). The compil' +
    'er skips it, but the IDE reads it: without it the unit is plain code to the project manager, the designer and the auto-create list. Reported cases (option cases): missing: the unit includes a form fil' +
    'e ({$R *.dfm}, {$R *.fmx}) but the entry has no comment. name: the name in the comment differs from the root object of the form file. kind: a frame without \": TFrame\", a data module without its clas' +
    's, a form with a class; the kind comes from the ancestor chain (unit, then index) and the case is silent when it is unknown. superfluous: a comment on a unit without a form file. Silent for entries wh' +
    'ose unit or form file cannot be read and for inactive {$IFDEF} branches; a missing form file is reported by form-resource-missing. Quick fixes (safe) add, rename, change or remove the comment and also' +
    ' adjust <Form> and <DesignClass> of the .dproj, so that project-files-out-of-sync stays silent.",',
    '      "bad": "uses\n  Haupt in ''Haupt.pas'',            // Haupt.pas: {$R *.dfm}, TfrmHaupt\n  Rahmen in ''Rahmen.pas'' {fraRahmen};  // TFrame",',
    '      "good": "uses\n  Haupt in ''Haupt.pas'' {frmHaupt},\n  Rahmen in ''Rahmen.pas'' {fraRahmen: TFrame};",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "missing",',
    '            "name",',
    '            "kind",',
    '            "superfluous"',
    '          ],',
    '          "description": "Checked cases: missing, name, kind, superfluous."',
    '        }',
    '      ],',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "memory-manager-not-first",',
    '      "name": "Memory manager not the first unit of the .dpr",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A replacement memory manager (FastMM4, FastMM5, ShareMem, SimpleShareMem, BorlndMM; option units) must be the first unit in the uses clause of the .dpr. Every unit before it has ' +
    'already allocated memory with the default manager in its initialization; freeing that memory with the new manager gives Invalid pointer operation on exit, false leak reports or crashes across DLL boun' +
    'daries. Programs and libraries; entries in inactive {$IFDEF} branches do not count. Quick fix (safe): move the unit to the front of the uses clause.",',
    '      "bad": "program Kasse;\nuses\n  Vcl.Forms,\n  FastMM4,\n  Haupt in ''Haupt.pas'' {frmHaupt};",',
    '      "good": "program Kasse;\nuses\n  FastMM4,\n  Vcl.Forms,\n  Haupt in ''Haupt.pas'' {frmHaupt};",',
    '      "options": [',
    '        {',
    '          "name": "units",',
    '          "type": "string-list",',
    '          "default": [',
    '            "FastMM4",',
    '            "FastMM5",',
    '            "ShareMem",',
    '            "SimpleShareMem",',
    '            "BorlndMM"',
    '          ],',
    '          "description": "Units that replace the memory manager."',
    '        }',
    '      ],',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "application-startup-order",',
    '      "name": "Statement at the wrong place in the program start",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "Some statements in the main block of a VCL or FMX program only work at a certain place. Reported cases (option cases): after-run: Application.CreateForm after Application.Run onl' +
    'y runs when the program ends. taskbar: Application.MainFormOnTaskbar after the first CreateForm no longer affects the main form. style: TStyleManager.TrySetStyle or SetStyle after the first CreateForm' +
    ' (the main form is created unstyled and switches visibly). datamodules-first (off by default): a data module created after a form that may already use it in OnCreate; the kind comes from the form comm' +
    'ent of the .dpr. Only statements at statement start in active branches; console programs, services and libraries are not checked. Application.Initialize is checked by project-source-layout. Quick fix:' +
    ' move the line before the first CreateForm or before Run, when the statement stands alone on its line.",',
    '      "bad": "begin\n  Application.Initialize;\n  Application.CreateForm(TfrmHaupt, frmHaupt);\n  Application.MainFormOnTaskbar := True;\n  Application.Run;\nend.",',
    '      "good": "begin\n  Application.Initialize;\n  Application.MainFormOnTaskbar := True;\n  Application.CreateForm(TfrmHaupt, frmHaupt);\n  Application.Run;\nend.",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "after-run",',
    '            "taskbar",',
    '            "style"',
    '          ],',
    '          "description": "Checked cases: after-run, taskbar, style, datamodules-first."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-define-scope",',
    '      "name": "{$DEFINE} in the .dpr does not apply to the units",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "Directives in the .dpr only apply to the .dpr itself, not to the units of the project. Reported cases (option cases): define: {$DEFINE X} in the .dpr while a unit entered in the ' +
    'project (X in ''X.pas'') tests X with {$IFDEF X}, {$IFNDEF X} or Defined(X) in {$IF}/{$ELSEIF}, and X is not in DCC_Define of the .dproj; that branch is never active in the unit. The message names up to' +
    ' three units. switches (as a hint): compiler switches in the .dpr such as {$R+}, {$Q+}, {$O-}, {$C+} and their long forms, which do not reach the units either. Only programs and libraries; directives ' +
    'in inactive branches do not count; units that cannot be read are skipped. Quick fix for define: add X to DCC_Define of the base configuration of the .dproj and remove the directive from the .dpr.",',
    '      "bad": "program Kasse;\n{$DEFINE KASSE_DEMO}   // Haupt.pas: {$IFDEF KASSE_DEMO}\nuses\n  Haupt in ''Haupt.pas'';",',
    '      "good": "// Kasse.dproj, base configuration:\n<DCC_Define>KASSE_DEMO;$(DCC_Define)</DCC_Define>",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "define",',
    '            "switches"',
    '          ],',
    '          "description": "Checked cases: define, switches."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "undefined-conditional",',
    '      "name": "Unknown conditional symbol",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A conditional directive tests a symbol that nothing sets: {$IFDEF DEBGU} is no error for the compiler, the branch is simply never active ({$IFNDEF DEBGU} is always active). Repor' +
    'ted are {$IFDEF}, {$IFNDEF} and Defined(…) in {$IF} and {$ELSEIF} whose symbol is in none of the sources the compiler takes it from: compiler defaults for any platform or version (MSWINDOWS, WIN64, VE' +
    'R370 …), DCC_Define of the .dproj in any configuration or platform (a symbol set only in Release counts as known when Debug is checked, too), {$DEFINE} in the file itself or in its include files, and ' +
    'the symbols of conditionals.external (set from outside by the build, e.g. on the command line or a build server). The message suggests the closest known symbol (\"did you mean DEBUG?\"); quick fix: re' +
    'place the symbol. A {$DEFINE} in another unit does not count, because Delphi does not pass definitions from unit to unit. Silent without a project (project group unknown, no readable .dproj) and in fi' +
    'les with {$I} files that cannot be read, because what they define is unknown. The overview of all symbols of a project (queries, definitions, configurations, symbols never defined or never queried) is' +
    ' the command atlas.server.conditionalSymbols and the MCP tool get_conditional_symbols.",',
    '      "bad": "{$IFDEF DEBGU}\n  Protokoll.Ausfuehrlich := True;\n{$ENDIF}",',
    '      "good": "{$IFDEF DEBUG}\n  Protokoll.Ausfuehrlich := True;\n{$ENDIF}",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "project-output-shared",',
    '      "name": "Platforms share the output folder",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "Two platforms of the .dproj write their .dcu files (or programs, packages, .dcp files) to the same folder, for example .\\Dcu for Win32 and Win64. They overwrite each other; afte' +
    'r switching the platform errors like F2051 follow, or the linker takes the wrong units. Evaluated per configuration and platform with inheritance, as the DprojReader reads them, with $(Platform) and $' +
    '(Config) inserted and paths normalized; folders with an unknown macro do not count. Option paths selects the output settings (default DCC_DcuOutput, DCC_ExeOutput, DCC_BplOutput, DCC_DcpOutput). Optio' +
    'n cases: platforms (two platforms share a folder) and configurations (off by default: two configurations of one platform share a folder, e.g. Debug and Release). Reported at the project name of the .d' +
    'pr or .dpk. Quick fix: append \\$(Platform)\\$(Config) (what is missing of it) to the value of the base configuration, offered only when the value is set there and the targets are separated afterwards' +
    '.",',
    '      "bad": "<PropertyGroup Condition=\"''$(Base)''!=''''\">\n  <DCC_DcuOutput>.\\Dcu</DCC_DcuOutput>   <!-- Win32 and Win64 -->\n</PropertyGroup>",',
    '      "good": "<PropertyGroup Condition=\"''$(Base)''!=''''\">\n  <DCC_DcuOutput>.\\Dcu\\$(Platform)\\$(Config)</DCC_DcuOutput>\n</PropertyGroup>",',
    '      "options": [',
    '        {',
    '          "name": "paths",',
    '          "type": "string-list",',
    '          "default": [',
    '            "DCC_DcuOutput",',
    '            "DCC_ExeOutput",',
    '            "DCC_BplOutput",',
    '            "DCC_DcpOutput"',
    '          ],',
    '          "description": "Output settings of the .dproj that are compared."',
    '        },',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "platforms"',
    '          ],',
    '          "description": "Checked cases: platforms, configurations."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "release-config-debug",',
    '      "name": "Release configuration with debug settings",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A release configuration that builds with debug settings only shows at the customer: slow, assertions active, debug information in the program. Checks the configurations of option' +
    ' configurations (default Release) for the settings of option settings: optimization (DCC_Optimize false), assertions (DCC_AssertionsAtRuntime true), debug-information (DCC_DebugInformation 2, full; 1,' +
    ' line numbers only for stack traces, does not count), local-symbols (DCC_LocalDebugSymbols true), debug-dcus (DCC_DebugDCUs true). Range and overflow checks are not in the list on purpose (a deliberat' +
    'e choice of many teams). Only values set in the .dproj count, with inheritance (base configuration, platform groups), not the defaults of the compiler. One message per configuration naming all affecte' +
    'd settings, at the project name of the .dpr or .dpk. Quick fix: set the release values in the PropertyGroup of the configuration, offered only when that fixes all platforms.",',
    '      "bad": "<PropertyGroup Condition=\"''$(Cfg_2)''!=''''\">   <!-- Release -->\n  <DCC_Optimize>false</DCC_Optimize>\n  <DCC_AssertionsAtRuntime>true</DCC_AssertionsAtRuntime>\n</PropertyGroup>",',
    '      "good": "<PropertyGroup Condition=\"''$(Cfg_2)''!=''''\">   <!-- Release -->\n  <DCC_Optimize>true</DCC_Optimize>\n  <DCC_AssertionsAtRuntime>false</DCC_AssertionsAtRuntime>\n</PropertyGroup>",',
    '      "options": [',
    '        {',
    '          "name": "configurations",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Release"',
    '          ],',
    '          "description": "Configurations that must not build with debug settings."',
    '        },',
    '        {',
    '          "name": "settings",',
    '          "type": "string-list",',
    '          "default": [',
    '            "optimization",',
    '            "assertions",',
    '            "debug-information",',
    '            "local-symbols",',
    '            "debug-dcus"',
    '          ],',
    '          "description": "Checked settings: optimization, assertions, debug-information, local-symbols, debug-dcus."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "release-build-events",',
    '      "name": "Build event not portable or unchecked",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "Pre-build, pre-link and post-build events of the .dproj (PreBuildEvent, PreLinkEvent, PostBuildEvent) copy files, create resources or sign; their mistakes only show on another ma' +
    'chine or in the release build. Evaluated per configuration and platform with inheritance (base configuration, configuration, platform groups), as the DprojReader reads them; macros the .dproj does not' +
    ' set ($(OUTPUTPATH), $(PROJECTDIR), $(BDS)) stay as they are. Reported cases (option cases): absolute-path: a drive path (C:\\Tools) or UNC path (\\\\server\\share) outside the project folder; macros,' +
    ' relative paths and paths inside the project folder are fine. single-configuration: of the configurations of option configurations (default Debug and Release) an event is set only in some, per platfor' +
    'm; different commands do not count. unchecked-command: copy, xcopy, del, erase, move or robocopy whose result nobody checks: neither the line itself nor the next one evaluates errorlevel, the line has' +
    ' no ||, and it is not the last command of the event (its exit code stops the build). With <Event>IgnoreExitCode true or <Event>CancelOnError false in the .dproj the last command counts too. Detecting ' +
    'unchecked commands is a heuristic; batch logic over several lines stays silent when in doubt. A message names the level where the event is set (project, configuration, platform) and is reported once p' +
    'er level, at the project name of the .dpr or .dpk. Option ignore: patterns (* and ?) for events that are local on purpose, as Configuration|Platform|Event (e.g. Debug|*|PostBuildEvent) or only the eve' +
    'nt name.",',
    '      "bad": "<PropertyGroup Condition=\"''$(Cfg_2_Win64)''!=''''\">   <!-- Release, Win64 only -->\n  <PostBuildEvent>copy \"$(OUTPUTPATH)\" C:\\Tools\\Kasse\\</PostBuildEvent>\n</PropertyGroup>",',
    '      "good": "<PropertyGroup Condition=\"''$(Base)''!=''''\">   <!-- Debug and Release -->\n  <PostBuildEvent>copy \"$(OUTPUTPATH)\" \"$(PROJECTDIR)\\..\\Deploy\\\"&#13;&#10;if errorlevel 1 exit 1</PostB' +
    'uildEvent>\n</PropertyGroup>",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "absolute-path",',
    '            "single-configuration",',
    '            "unchecked-command"',
    '          ],',
    '          "description": "Checked cases: absolute-path, single-configuration, unchecked-command."',
    '        },',
    '        {',
    '          "name": "configurations",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Debug",',
    '            "Release"',
    '          ],',
    '          "description": "Configurations that must have the same events (case single-configuration)."',
    '        },',
    '        {',
    '          "name": "ignore",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Events that are local on purpose: patterns (* and ?) as Configuration|Platform|Event or the event name."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "package-kind-mismatch",',
    '      "name": "Runtime and design-time package mixed up",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A runtime package ({$RUNONLY}) must not need anything from the IDE, and a design-time package ({$DESIGNONLY}) must not be required by a package that is not one. Otherwise the pac' +
    'kage cannot be installed, or an application built with runtime packages does not start. Reported cases (option cases): design-requires: a {$RUNONLY} package requires an IDE package (option packages, d' +
    'efault designide; at the requires entry) or a unit from contains uses an IDE unit (option units, default DesignIntf, DesignEditors, ToolsAPI; at the directive). register: a {$RUNONLY} package contains' +
    ' a unit that declares procedure Register in its interface; the IDE never installs it (at the directive, naming the unit). requires-designonly: a package without {$DESIGNONLY} requires a {$DESIGNONLY} ' +
    'package whose .dpk lies next to this one or in a neighbouring folder of the same name (Name.dpk, ..\\Name\\Name.dpk). Units and other packages are read from disk; files that cannot be read are skipped' +
    ', inactive branches do not count. Quick fix (safe) only for design-requires when no unit of contains uses an IDE unit: remove the requires entry.",',
    '      "bad": "package MeineControls;\n{$RUNONLY}\nrequires\n  rtl, vcl, designide;   // runtime package requires designide",',
    '      "good": "package MeineControls;\n{$RUNONLY}\nrequires\n  rtl, vcl;\n// Register and editors in a {$DESIGNONLY} package MeineControlsDesign",',
    '      "options": [',
    '        {',
    '          "name": "cases",',
    '          "type": "string-list",',
    '          "default": [',
    '            "design-requires",',
    '            "register",',
    '            "requires-designonly"',
    '          ],',
    '          "description": "Checked cases: design-requires, register, requires-designonly."',
    '        },',
    '        {',
    '          "name": "packages",',
    '          "type": "string-list",',
    '          "default": [',
    '            "designide"',
    '          ],',
    '          "description": "Packages of the IDE that a runtime package must not require."',
    '        },',
    '        {',
    '          "name": "units",',
    '          "type": "string-list",',
    '          "default": [',
    '            "DesignIntf",',
    '            "DesignEditors",',
    '            "ToolsAPI"',
    '          ],',
    '          "description": "Units of the IDE that a runtime package must not use."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "ota-notifier-not-removed",',
    '      "name": "IDE notifier without RemoveNotifier",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "AddNotifier on IOTAServices, IOTAEditorServices, IOTAModule and so on (or another pair from registerPairs) whose index never reaches RemoveNotifier: the call is a statement witho' +
    'ut assignment, or the variable it is assigned to is never passed to RemoveNotifier in the unit (in finalization, a destructor or Destroyed). The IDE then calls the notifier after the package is unload' +
    'ed, in memory that no longer holds the code. Register… calls inside the procedure Register are exempt: the IDE removes those wizards itself. So is Result := X.AddNotifier(…) inside a method AddNotifie' +
    'r of your own (implementing an interface with its own notifier pair): the caller gets the index and removes it with RemoveNotifier. Medium confidence. Quick fix in methods: keep the index in a field (' +
    'FNotifierIndex in the private section) and add RemoveNotifier to the destructor, which is created if missing; in procedures of the unit: a global variable initialized with -1 and RemoveNotifier in fin' +
    'alization. No quick fix when the receiver is a parameter or local variable.",',
    '      "bad": "procedure Register;\nbegin\n  (BorlandIDEServices as IOTAServices).AddNotifier(TSpeicherNotifier.Create);\nend;",',
    '      "good": "var\n  NotifierIndex: Integer = -1;\n\nprocedure Register;\nbegin\n  NotifierIndex := (BorlandIDEServices as IOTAServices).AddNotifier(TSpeicherNotifier.Create);\nend;\n\ninitialization' +
    '\n\nfinalization\n  if NotifierIndex >= 0 then\n    (BorlandIDEServices as IOTAServices).RemoveNotifier(NotifierIndex);",',
    '      "options": [',
    '        {',
    '          "name": "registerPairs",',
    '          "type": "json",',
    '          "default": [',
    '            {',
    '              "open": "AddNotifier",',
    '              "close": "RemoveNotifier"',
    '            },',
    '            {',
    '              "open": "RegisterPackageWizard",',
    '              "close": "RemoveWizard"',
    '            }',
    '          ],',
    '          "description": "Pairs of the Open Tools API as [{\"open\": \"AddNotifier\", \"close\": \"RemoveNotifier\"}]; replaces the default."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "ota-entry-without-guard",',
    '      "name": "IDE entry point lets exceptions through",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A method that the IDE calls can let an exception through to the IDE, which shows it as an error message or, in the worst case, aborts saving or loading. Entry points are the publ' +
    'ic and published methods of a class that implements an interface from the interfaces option, also through ancestors (default IOTA*Notifier*, INTA*Notifier*, IOTA*Wizard*, IOTAKeyboardBinding, INTACust' +
    'omDrawMessage, IOTALocalMenu, IOTAProjectManagerMenu), the methods such a class passes to AddKeyBinding or AddMenuCommand, and in package units that hang menu entries into the IDE (INTAServices, MainM' +
    'enu, AddActionMenu, the editor or project manager menu) the methods a routine assigns to OnClick or OnExecute when it names TMenuItem or TAction; handlers of an own context menu are caught by the appl' +
    'ication. Reported when the body contains something that can raise (a call, raise, a cast with as) outside a try … except that catches every exception and outside the call of a guard routine from the g' +
    'uards option; a raise in the handler counts. Built-in and pure RTL routines (Length, Assigned, Supports, Copy, SameText …), type casts (also T…(x) and I…(x) with types the index does not know, such as' +
    ' VCL types), inherited, anonymous methods (they run later) and calls of routines of the unit whose body cannot raise do not count. Bodies that only assign values (fields, Result) stay silent. High con' +
    'fidence. Quick fixes: pass the body as an anonymous method to the first guard routine (with a parenthesis the entry is the beginning of the call, e.g. \"TAtlasGuard.Run(TAtlasFeature.Menu, \"; not whe' +
    'n the body uses Result, var or out parameters or inherited), or, with a field of type ILogger, wrap it in try … except and log the message with Error.",',
    '      "bad": "procedure TSaveNotifier.FileNotification(NotifyCode: TOTAFileNotification;\n  const FileName: string; var Cancel: Boolean);\nbegin\n  if FileName = '''' then\n    raise Exception.Create(''l' +
    'eer'');\nend;",',
    '      "good": "procedure TSaveNotifier.FileNotification(NotifyCode: TOTAFileNotification;\n  const FileName: string; var Cancel: Boolean);\nbegin\n  try\n    Pruefen(FileName);\n  except\n    on E: Ex' +
    'ception do\n      FLogger.Error(E.Message);\n  end;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "guards",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Guard routines that protect the body, e.g. TAtlasGuard.Run; the text before a parenthesis counts. The quick fix uses the first entry, with a parenthesis as the beginning of t' +
    'he call."',
    '        },',
    '        {',
    '          "name": "interfaces",',
    '          "type": "string-list",',
    '          "default": [',
    '            "IOTA*Notifier*",',
    '            "INTA*Notifier*",',
    '            "IOTA*Wizard*",',
    '            "IOTAKeyboardBinding",',
    '            "INTACustomDrawMessage",',
    '            "IOTALocalMenu",',
    '            "IOTAProjectManagerMenu"',
    '          ],',
    '          "description": "Interfaces whose methods are entry points (patterns with * and ?)."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "windows-hook-unsafe",',
    '      "name": "Hook or window procedure without boundary, forwarding or teardown",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A hook procedure (SetWindowsHookEx) or a replaced window procedure (SetWindowLong(Ptr) with GWL(P)_WNDPROC, also through MakeObjectInstance directly or in a variable, or WindowPr' +
    'oc := of a foreign control) runs in an IDE plug-in for every matching message of the IDE. Three findings: 1. Without boundary: the hook or raw window procedure contains something that can raise (same ' +
    'assessment as ota-entry-without-guard: calls, raise, casts with as) outside a try … except that catches everything and outside a guard routine from the guards option; the exception runs back through W' +
    'indows code and terminates the IDE or leaves it broken. Unlike there, calls also count when the body consists only of assignments (Result := GHook.HandleHook(…)); if the called method is in the unit, ' +
    'the boundary may be inside it. Common Windows API routines that report errors through their return value (GetKeyState, PostMessage, GetWindowRect, SetEvent) do not count; SendMessage does. Methods ass' +
    'igned to WindowProc are not checked for this, the VCL catches their exceptions in TWinControl.MainWndProc. 2. Chain broken: the procedure passes the message on on no path: a hook procedure never calls' +
    ' CallNextHookEx, a window procedure calls neither the saved old procedure (CallWindowProc, FOldWndProc(Message)) nor DefWindowProc, DefaultHandler, Dispatch or inherited, and does not pass its var mes' +
    'sage parameter to another routine; other plug-ins and the IDE miss messages. Routines and methods of the unit that it hands over to count too (up to four levels); if the call goes to another unit with' +
    ' all values of the message, the rule stays silent. A message swallowed on purpose (Exit(1) in one branch) stays silent as long as another path forwards. 3. Not released: the handle from SetWindowsHook' +
    'Ex goes into a field or a unit variable and neither the destructor, BeforeDestruction, the finalization section, a finally block nor a routine from the teardown option calls UnhookWindowsHookEx with i' +
    't; likewise a window procedure that is not set back to the saved one, even if a second control is restored. Routines of the unit that these call count too (up to four levels: Destroy → Cancel → Unhook' +
    '). Silent: a hook released in the same routine (try … finally UnhookWindowsHookEx), handles and controls in local variables, in a program or library everything the main block or a routine it calls rel' +
    'eases, window procedures of own controls (WndProc overridden, WindowProc := on Self; for the third finding also a method of the class assigned to WindowProc of a published component of the form or of ' +
    'a field created with Create(Self): they die with the class). Outside packages the messages speak of the program instead of the IDE. Confidence medium. Quick fix for 1: run the body through the first g' +
    'uard routine or wrap it in try … except with a message via an ILogger field; no quick fix for 2 and 3.",',
    '      "bad": "function PickMouse(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;\nbegin\n  if ACode = HC_ACTION then\n    GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);   // (1)\n  Re' +
    'sult := 1;                                   // (2) CallNextHookEx missing\nend;\n\nprocedure TPicker.Start;\nbegin\n  FHook := SetWindowsHookEx(WH_MOUSE_LL, @PickMouse, HInstance, 0);  // (3) never r' +
    'eleased\nend;",',
    '      "good": "function PickMouse(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;\nbegin\n  if ACode = HC_ACTION then\n    TAtlasGuard.Run(TAtlasFeature.Tracker,\n      procedure\' +
    'n      begin\n        GPicker.Pick(PMSLLHOOKSTRUCT(ALParam).pt);\n      end);\n  Result := CallNextHookEx(GPicker.Hook, ACode, AWParam, ALParam);\nend;\n\ndestructor TPicker.Destroy;\nbegin\n  if FHoo' +
    'k <> 0 then\n    UnhookWindowsHookEx(FHook);\n  inherited;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "guards",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Guard routines that protect the body of a hook or window procedure, e.g. TAtlasGuard.Run; the text before a parenthesis counts. The quick fix uses the first entry, with a par' +
    'enthesis as the beginning of the call."',
    '        },',
    '        {',
    '          "name": "teardown",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Further teardown routines besides Destroy, BeforeDestruction, finalization and finally blocks, as Class.Method or name (patterns with * and ?)."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "register-does-work",',
    '      "name": "Register starts work instead of only registering",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "The procedure Register of a package (or another entry routine from the entries option) starts work instead of only registering: a call from workCalls (default Sleep, WaitFor…, Cr' +
    'eateProcess, ShellExecute…, Application.CreateForm, ShowModal, ShowMessage, MessageDlg, TTask.Run, TThread.CreateAnonymousThread) or creating a class from workClasses or one of its descendants (defaul' +
    't TTimer, TThread, TForm, THTTPClient, TIdHTTP). Register runs while the IDE starts, in no guaranteed order of the packages; work there lengthens the start and may touch packages that are not loaded y' +
    'et. Routines of the unit that are only reached from the entry routine (free routines of the implementation part, private methods of the same class) are checked too; anonymous methods and routines pass' +
    'ed as arguments run later and do not count. Registering stays allowed (RegisterPackageWizard, RegisterComponents, AddNotifier …). An entry with a dot matches the whole routine name (*.RegisterModule),' +
    ' without a dot only free routines. High confidence in the entry routine, medium in a helper. No quick fix: move the start into a wizard, a notifier or the feature table.",',
    '      "bad": "procedure Register;\nbegin\n  GTimer := TTimer.Create(nil);\n  GTimer.Enabled := True;\n  RegisterPackageWizard(TMyWizard.Create);\nend;",',
    '      "good": "procedure Register;\nbegin\n  // The wizard starts the timer once the IDE has loaded.\n  RegisterPackageWizard(TMyWizard.Create);\nend;",',
    '      "options": [',
    '        {',
    '          "name": "workCalls",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Sleep",',
    '            "WaitFor*",',
    '            "CreateProcess",',
    '            "ShellExecute*",',
    '            "Application.CreateForm",',
    '            "ShowModal",',
    '            "ShowMessage",',
    '            "MessageDlg",',
    '            "TTask.Run",',
    '            "TThread.CreateAnonymousThread"',
    '          ],',
    '          "description": "Calls that count as work; with a dot the whole call (TTask.Run), otherwise the last name part; patterns with * and ?."',
    '        },',
    '        {',
    '          "name": "workClasses",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TTimer",',
    '            "TThread",',
    '            "TForm",',
    '            "THTTPClient",',
    '            "TIdHTTP"',
    '          ],',
    '          "description": "Classes whose creation counts as work, including their descendants."',
    '        },',
    '        {',
    '          "name": "entries",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Register"',
    '          ],',
    '          "description": "Entry routines, e.g. also *.RegisterModule; with a dot the whole name, otherwise only free routines."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "modal-in-ide-callback",',
    '      "name": "Modal dialog in the middle of an IDE event",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A modal dialog (ShowModal, MessageDlg, TaskMessageDlg, ShowMessage, TTaskDialog.Execute, Application.MessageBox, InputQuery, InputBox) or Application.ProcessMessages inside an ID' +
    'E event opens a message loop while the IDE is in the middle of compiling, saving, loading or stopping the debugger: reentry (a second build, a second save), notifiers running in an unexpected order, c' +
    'rashes on closing. Entry points are the public and published methods of a class that implements an interface from the callbacks option, also through ancestors; an entry is Interface.Method (patterns w' +
    'ith * and ?), without a method part every method counts (default BeforeCompile, AfterCompile and FileNotification of IOTAIDENotifier*, all methods of IOTACompileNotifier*, IOTADebuggerNotifier*, IOTAM' +
    'oduleNotifier*, IOTAEditorNotifier*). The rule follows calls through the index across units up to maxDepth call levels (default 5), only where the index knows exactly one target: a call through an int' +
    'erface or a virtual method counts only with exactly one body. Every call in the entry point that reaches a call from modalCalls is reported with its shortest chain in the message, even if several call' +
    's get there through the same routine; a name with a dot also matches the type of the receiver (mDialog.Execute with mDialog: TTaskDialog). A field, a variable or a property with such a name is not a c' +
    'all. Silent: everything inside the call of a routine from deferrers (default TAtlasMainThread.Queue, ForceQueue and Post, TThread.Queue, ForceQueue and CreateAnonymousThread, TTask.Run, calls on a tim' +
    'er); anonymous methods and method references passed there run after the event. Routines assigned to an event (On…) or a timer do not count as calls either; anonymous methods passed to other routines (' +
    'guard routines such as TAtlasGuard.Run) do. The rule does not see conditions (a parameter that turns asking off), so the confidence is medium. No quick fix: ask after the event (queue it to the main t' +
    'hread and remove it on unload) or before the build.",',
    '      "bad": "procedure TAtlasTaskRunner.BeforeCompile(const AProject: IOTAProject;\n  AIsCodeInsight: Boolean; var ACancel: Boolean);\nbegin\n  // TrustedBeforeBuild → TAtlasTaskTrust.Check → AskTrus' +
    't → TTaskDialog.Execute\n  if not TrustedBeforeBuild(AProject, True) then\n    ACancel := True;\nend;",',
    '      "good": "procedure TAtlasTaskRunner.BeforeCompile(const AProject: IOTAProject;\n  AIsCodeInsight: Boolean; var ACancel: Boolean);\nbegin\n  // Decide without asking; ask after the event.\n  if n' +
    'ot TrustedBeforeBuild(AProject, False) then\n  begin\n    ACancel := True;\n    // FWindow: own window of the plug-in (AllocateHWnd), released on unload; its handler of WM_ASK_TRUST asks.\n    // Insi' +
    'de Atlas: TAtlasMainThread.Queue(TAtlasFeature.Tasks, ...).\n    PostMessage(FWindow, WM_ASK_TRUST, 0, 0);\n  end;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "callbacks",',
    '          "type": "string-list",',
    '          "default": [',
    '            "IOTAIDENotifier*.BeforeCompile",',
    '            "IOTAIDENotifier*.AfterCompile",',
    '            "IOTAIDENotifier*.FileNotification",',
    '            "IOTACompileNotifier*",',
    '            "IOTADebuggerNotifier*",',
    '            "IOTAModuleNotifier*",',
    '            "IOTAEditorNotifier*"',
    '          ],',
    '          "description": "Entry points as Interface.Method (patterns with * and ?); without a method part every public and published method of a class that implements the interface counts."',
    '        },',
    '        {',
    '          "name": "modalCalls",',
    '          "type": "string-list",',
    '          "default": [',
    '            "ShowModal",',
    '            "MessageDlg",',
    '            "MessageDlgPos",',
    '            "MessageDlgPosHelp",',
    '            "TaskMessageDlg",',
    '            "TaskMessageDlgPos",',
    '            "TaskMessageDlgPosHelp",',
    '            "ShowMessage",',
    '            "ShowMessageFmt",',
    '            "ShowMessagePos",',
    '            "TTaskDialog.Execute",',
    '            "Application.MessageBox",',
    '            "Application.ProcessMessages",',
    '            "InputQuery",',
    '            "InputBox"',
    '          ],',
    '          "description": "Calls that open a message loop; with a dot the receiver or its type and the name (TTaskDialog.Execute), otherwise the name; patterns with * and ?."',
    '        },',
    '        {',
    '          "name": "deferrers",',
    '          "type": "string-list",',
    '          "default": [',
    '            "TAtlasMainThread.Queue",',
    '            "TAtlasMainThread.ForceQueue",',
    '            "TAtlasMainThread.Post",',
    '            "TThread.Queue",',
    '            "TThread.ForceQueue",',
    '            "TThread.CreateAnonymousThread",',
    '            "TTask.Run",',
    '            "*Timer*.*"',
    '          ],',
    '          "description": "Routines that run what they get after the event; their calls including the arguments are not followed. With a dot the last two name parts of the call, otherwise the last one;' +
    ' patterns with * and ?."',
    '        },',
    '        {',
    '          "name": "maxDepth",',
    '          "type": "integer",',
    '          "default": 5,',
    '          "description": "Call levels from the entry point that the rule follows; 0 checks only the entry point itself."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-test-without-assert",',
    '      "name": "DUnitX test without assert",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A [Test] or [TestCase] method that calls no check, neither itself nor through its local routines, methods of the same class, routines of the unit or free routines of other units ' +
    'known to the symbol index (AssertTextPair from a shared test unit): it is always green. Calls matching assertPatterns (default Assert.*, WillRaise*, Check*), System.Assert, TProperty.Check (Atlas.Test' +
    'ing.Properties) and calls on classes with Assert in their name (TRuleAssert.Reports) count as checks. Tests with [WillRaise] or [Ignore] stay silent. High confidence. Quick fixes: insert Assert.Pass a' +
    's a placeholder, or jump to the method.",',
    '      "bad": "[Test]\nprocedure TImportTests.LeereDateiWirdGelesen;\nbegin\n  FImport.Laden(''leer.csv'');\nend;",',
    '      "good": "[Test]\nprocedure TImportTests.LeereDateiWirdGelesen;\nbegin\n  FImport.Laden(''leer.csv'');\n  Assert.AreEqual(0, FImport.Anzahl);\nend;",',
    '      "options": [',
    '        {',
    '          "name": "assertPatterns",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Assert.*",',
    '            "WillRaise*",',
    '            "Check*"',
    '          ],',
    '          "description": "Calls that count as a check, as patterns with * and ?; replaces the default."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-testcase-mismatch",',
    '      "name": "TestCase does not match the method",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A [TestCase] whose values DUnitX cannot pass to the method, which only shows when the tests run: the number of values differs from the number of parameters (DUnitX calls through ' +
    'RTTI, default values do not count), a value does not fit the type of its parameter, or the method has no parameters at all. Values are split like DUnitX does: at every character of the separator (thir' +
    'd argument, default comma; no quotes), an empty text gives no value. Checked types: integers (decimal or hex, $FF, 0xFF), floating point (point or comma as decimal separator, DUnitX turns a comma into' +
    ' a point), Boolean (True or False) and enumerations declared in the same file (by name); other types are not checked, nor are values that are not a string literal (a constant, ''a'' + ''b''). Besides Test' +
    'Case(''Name'', ''Values''[, ''Separator'']) the newer forms TestCase(''Values''[, ''Separator''[, Trim]]) and NamedTestCase(''Name'', ''Values'') are recognized. Two arguments without a Boolean are ambiguous when t' +
    'he second one contains no letters or digits (''],{,}'', ''/''): older DUnitX versions only know TestCase(''Name'', ''Values''), so the reading whose number of values fits the method counts. Only in test units' +
    ' (uses DUnitX.TestFramework, TestFramework or TestInsight.*). High confidence. No quick fix: what was meant is unclear.",',
    '      "bad": "[Test]\n[TestCase(''Rest'', ''7,2'')]\nprocedure Teile(A, B, Rest: Integer);",',
    '      "good": "[Test]\n[TestCase(''Rest'', ''7,2,1'')]\nprocedure Teile(A, B, Rest: Integer);",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-fixture-not-registered",',
    '      "name": "DUnitX fixture never registered",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A test class DUnitX never sees, so its tests are silently missing. DUnitX finds test classes through RegisterTestFixture or, when the runner in the .dpr sets UseRTTI := True (DUn' +
    'itX project template), through the [TestFixture] attribute. 1. Not registered: a class with [Test] or [TestCase] methods that neither the initialization section of the unit nor a routine of the unit c' +
    'alled from there names (TDUnitX.RegisterTestFixture(TClass), own helpers such as Register([TA, TB])) and no other unit of its projects names, and that either has no [TestFixture] or belongs to a proje' +
    'ct whose .dpr creates a runner (TDUnitX.CreateRunner) without UseRTTI := True. A call from the option registrationCalls in initialization (an own registration function that finds all classes) counts f' +
    'or all classes of the unit. Generic and abstract classes and ancestors of other classes in the file stay silent. Quick fixes: add TDUnitX.RegisterTestFixture(TClass); to initialization, creating the s' +
    'ection if needed; with an RTTI runner also add [TestFixture] in front of the class. 2. Unit in no test project: the group has test projects, but none contains the unit. Quick fix with exactly one test' +
    ' project: add the unit to the uses of the .dpr and as DCCReference to the .dproj. Only in test units and only with the projects of the group known; without them the rule stays silent. Medium confidenc' +
    'e.",',
    '      "bad": "[TestFixture]\nTImportTests = class\n  …\nend;\n…\nend.",',
    '      "good": "[TestFixture]\nTImportTests = class\n  …\nend;\n…\ninitialization\n  TDUnitX.RegisterTestFixture(TImportTests);\nend.",',
    '      "options": [',
    '        {',
    '          "name": "registrationCalls",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Own registration functions that register all test classes of a unit when called in initialization, as Name or Class.Name."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-istrue-equality",',
    '      "name": "Assert.IsTrue with a comparison instead of AreEqual",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "Assert.IsTrue(A = B), Assert.IsFalse(A <> B), Assert.IsTrue(X = nil), Assert.IsTrue(Assigned(X)) and the same with not: when the test fails, DUnitX only reports that the conditio' +
    'n does not hold, without the compared values. Assert.AreEqual or AreNotEqual shows expected and actual, IsNull and IsNotNull say what was found. Quick fix (safe): AreEqual or AreNotEqual with the cons' +
    'tant or literal first as the expected value, AreSame or AreNotSame for two objects or two interfaces, IsNull or IsNotNull for nil and Assigned; a message argument is kept. It is offered only when an o' +
    'verload certainly fits: both sides string, Boolean or an integer up to Integer, for nil and Assigned a class, an interface or a pointer. Floating point (AreEqual needs a tolerance), Cardinal, Int64, N' +
    'ativeInt (Length of a dynamic array), enumerations, sets and unknown types get the hint without a fix (AreEqual<T> with an explicit type, or with a tolerance). Records (AreEqual<T> compares bytes inst' +
    'ead of using their =) and nil or Assigned on method pointers and method references stay silent: no assertion fits them. Only in test units (uses DUnitX.TestFramework, TestFramework or TestInsight.*). ' +
    'High confidence.",',
    '      "bad": "Assert.IsTrue(FFake.Calls = 1, ''Aufrufe'');",',
    '      "good": "Assert.AreEqual(1, FFake.Calls, ''Aufrufe'');",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "dunitx-swapped-expected",',
    '      "name": "Expected and actual value swapped",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "Assert.AreEqual, AreNotEqual, AreSame or AreNotSame whose first argument is neither a literal nor a constant while the second one is: DUnitX takes the expected value first, so th' +
    'e failure message reports the constant as the actual value and the computed value as the expected one, which misleads. Constants are literals, True, False, nil, declared constants and enumeration valu' +
    'es, also with a sign or combined with operators. Quick fix (safe): swap the two arguments; further arguments (message, tolerance) stay. Calls with two constants or two computed values stay silent. Onl' +
    'y in test units (uses DUnitX.TestFramework, TestFramework or TestInsight.*). High confidence.",',
    '      "bad": "Assert.AreEqual(FList.Count, 4);",',
    '      "good": "Assert.AreEqual(4, FList.Count);",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "dunitx-setup-not-torn-down",',
    '      "name": "Field created in Setup, not freed in TearDown",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A field of a test class that the [Setup] method (or [SetupFixture]) assigns a new object (TFake.Create …) and the matching [TearDown] method (or [TearDownFixture]) neither frees ' +
    'with Free, FreeAndNil, DisposeOf or Destroy nor sets to nil: every single test leaks the object. Methods of the same class that TearDown calls directly count as well (one level). Fields of an interfac' +
    'e type (reference counting) and objects with an owner (TButton.Create(FForm)) stay silent. With the option managedFields (default on) also string and dynamic array fields that Setup fills and TearDown' +
    ' does not clear: the DUnitX leak monitor counts their memory against each test. Without a TearDown method there is one finding on Setup for all fields. Quick fix (safe): FreeAndNil(FField); (without S' +
    'ysUtils FField.Free; FField := nil;) or FField := ''''; / FField := nil; at the end of TearDown; without TearDown it creates the method with its attribute and declaration. Only in test units (uses DUnit' +
    'X.TestFramework, TestFramework or TestInsight.*). Medium confidence: frees in deeper helper methods are not followed.",',
    '      "bad": "[Setup]\nprocedure Setup;\n…\nprocedure TFallTests.Setup;\nbegin\n  FFake := TFakeLookup.Create;\nend;",',
    '      "good": "[TearDown]\nprocedure TearDown;\n…\nprocedure TFallTests.TearDown;\nbegin\n  FreeAndNil(FFake);\nend;",',
    '      "options": [',
    '        {',
    '          "name": "managedFields",',
    '          "type": "boolean",',
    '          "default": true,',
    '          "description": "Also report string and dynamic array fields that Setup fills and TearDown does not clear."',
    '        }',
    '      ],',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "dunitx-leak-monitor",',
    '      "name": "DUnitX test program without leak monitor",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A program (.dpr) that uses DUnitX.TestFramework but no leak monitor of DUnitX (DUnitX.MemoryLeakMonitor.FastMM4 or .FastMM5): without one DUnitX measures no leaks per test, so th' +
    'e test marks in the editor never show them. DUnitX.MemoryLeakMonitor.Default does not count, it measures nothing. Reported at the DUnitX.TestFramework entry. Quick fix (safe): add the monitor to uses,' +
    ' DUnitX.MemoryLeakMonitor.FastMM5 when the program uses FastMM5, otherwise DUnitX.MemoryLeakMonitor.FastMM4, which also works with the memory manager of the RTL without FastMM4.pas. Units stay silent,' +
    ' as does a program whose project registers its own monitor (a unit uses IMemoryLeakMonitor according to the index). High confidence.",',
    '      "bad": "uses DUnitX.TestFramework, Fall.Tests;",',
    '      "good": "uses DUnitX.TestFramework, DUnitX.MemoryLeakMonitor.FastMM4, Fall.Tests;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "dunitx-ignore-without-reason",',
    '      "name": "[Ignore] without a reason",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "[Ignore] without an argument or with an empty reason ([Ignore('''')]): the test report does not say why the test does not run, and later nobody knows whether it may run again. Reas' +
    'ons that are not a string literal (a constant) count as given. Attributes are recognized by name (with or without unit and suffix Attribute), so the rule also works without DUnitX in the search path. ' +
    'Only in test units (uses DUnitX.TestFramework, TestFramework or TestInsight.*). High confidence. No quick fix: only the author knows the reason.",',
    '      "bad": "[Test, Ignore]\nprocedure Export;",',
    '      "good": "[Test, Ignore(''Waits for the new export format (#812)'')]\nprocedure Export;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-category-empty",',
    '      "name": "[Category] without a name",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "[Category('''')] or a category text that holds only commas and blanks ([Category('' , '')]): the test ends up in no category, a filter such as --include never finds it. Names that ar' +
    'e not a string literal count as given. Attributes are recognized by name, so the rule also works without DUnitX in the search path. Only in test units (uses DUnitX.TestFramework, TestFramework or Test' +
    'Insight.*). High confidence. No quick fix: the intended category is unknown.",',
    '      "bad": "[Test, Category('''')]\nprocedure Import;",',
    '      "good": "[Test, Category(''Slow'')]\nprocedure Import;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-fixture-without-test",',
    '      "name": "[TestFixture] without a test",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A class with [TestFixture] that has no method with [Test], [TestCase], [NamedTestCase] or [RepeatTest] and no published method (DUnitX takes published methods without attributes ' +
    'as tests): the class runs empty and the report looks green. Classes whose ancestor (other than TObject) is not declared in the same file stay silent, as do classes whose ancestor in the file has tests' +
    ' (inherited tests). Attributes are recognized by name, so the rule also works without DUnitX in the search path. Only in test units (uses DUnitX.TestFramework, TestFramework or TestInsight.*). Medium ' +
    'confidence. No quick fix.",',
    '      "bad": "[TestFixture]\nTKundeTests = class\npublic\n  procedure PruefeName;\nend;",',
    '      "good": "[TestFixture]\nTKundeTests = class\npublic\n  [Test]\n  procedure PruefeName;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-duplicate-attribute",',
    '      "name": "Duplicate attribute",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "The same DUnitX attribute twice on the same class or method: [Test] [Test], [Ignore] twice, [TestFixture] twice and so on. TestCase, NamedTestCase and Category may appear several' +
    ' times and are only reported when the arguments are the same (the case would run twice). Unknown attributes stay silent. Attributes are recognized by name, so the rule also works without DUnitX in the' +
    ' search path. Only in test units (uses DUnitX.TestFramework, TestFramework or TestInsight.*). High confidence. Quick fix (safe): remove the second one, alone on its line together with the line, in a l' +
    'ist together with its comma.",',
    '      "bad": "[Test]\n[Test]\nprocedure Speichern;",',
    '      "good": "[Test]\nprocedure Speichern;",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "dunitx-assert-pass",',
    '      "name": "Assert.Pass distorts the leak measurement",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "Assert.Pass in a unit that uses DUnitX.TestFramework (test methods and their helper routines). Assert.Pass ends the test with an exception whose object and message the leak monit' +
    'or of DUnitX (DUnitX.MemoryLeakMonitor.FastMM4 or .FastMM5) counts as a leak of the test. Write a real check or separate the test ([Ignore(''...'')] or its own category); for \"skipped because a tool is' +
    ' missing\" Exit ends the test without an exception. Silent in units without DUnitX.TestFramework (Assert.Pass means something else there) and in comments and strings. The quick fix of dunitx-test-with' +
    'out-assert inserts Assert.Fail(''Check missing''); instead, which counts as a check but stays red. High confidence, no quick fix: what belongs in its place is for you to decide.",',
    '      "bad": "if not FileExists(mGit) then\n  Assert.Pass(''git not installed'');",',
    '      "good": "if not FileExists(mGit) then\n  Exit;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-willraise-any",',
    '      "name": "Expected exception without a class",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "Assert.WillRaise without an exception class (one argument, or nil as the class) and Assert.WillRaiseAny in a unit that uses DUnitX.TestFramework. The test is also green for an ac' +
    'cess violation or an EListError, although the code crashes at a completely different place. Silent for Assert.WillRaise(Proc, EClass) and WillRaiseDescendant. For a deliberate \"any exception\" (fuzz ' +
    'tests) write // lsp-ignore: dunitx-willraise-any with a reason. Named constants (cAny = nil) are not recognized. Quick fix: when the anonymous method is exactly one call of a routine whose raises the ' +
    'index analysis knows completely (also over several call levels), the class is inserted: safe for exactly one class, otherwise one alternative per class. The class must be visible in the unit. High con' +
    'fidence.",',
    '      "bad": "Assert.WillRaise(\n  procedure\n  begin\n    TLspResourceStrings.Execute(nil);\n  end);",',
    '      "good": "Assert.WillRaise(\n  procedure\n  begin\n    TLspResourceStrings.Execute(nil);\n  end, EArgumentException);",',
    '      "safeFix": true',
    '    },',
    '{',
    '      "id": "dunitx-fixed-sleep",',
    '      "name": "Fixed wait in a test",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "Sleep, SleepEx or TThread.Sleep as a statement of a test method ([Test], [TestCase], [Setup], [TearDown] ...) outside a loop and an anonymous method. A fixed wait \"until the bac' +
    'kground is done\" is too short on a loaded machine and wasted on a fast one. Wait for a condition instead: TWait.ForCondition(...) from the helper unit Atlas.Testing.Wait (Setup/Vorlagen). Silent: Sle' +
    'ep in a loop with an exit condition, in an anonymous method (work of a helper thread) and in helper routines that are not test methods. For deliberate waiting (timers, deadlines) use // lsp-ignore: du' +
    'nitx-fixed-sleep with a reason. No fix: only the test knows which condition applies.",',
    '      "bad": "mFixture.Check.Want;\nSleep(300);\nmRun := mFixture.Check.Run;",',
    '      "good": "mFixture.Check.Want;\nTWait.ForCondition(\n  function: Boolean\n  begin\n    Result := mFixture.Check.Settled;\n  end, 5000, ''check settles'');\nmRun := mFixture.Check.Run;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dunitx-category-required",',
    '      "name": "Test class without the category of its module",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A DUnitX test class ([TestFixture]) without the category of its module, or with the category of another area. Without a category the tests of a module cannot be run on their own ' +
    '(--include:Atlas.IDE.Debugger). The tested unit is the name of the test unit without \".Tests\"; a test unit without such a name counts the units of its uses clause. The category per unit comes from t' +
    'he option categories (first matching row wins). Without the option, and for units no row matches, the rule is silent. Quick fixes: insert [Category(''...'')] above the class, or replace the category of ' +
    'another area. Several [Category] attributes and comma separated names in one bracket count together.",',
    '      "bad": "[TestFixture]\nTWatchesTests = class\n  …\nend;",',
    '      "good": "[TestFixture]\n[Category(''Atlas.IDE.Debugger'')]\nTWatchesTests = class\n  …\nend;",',
    '      "options": [',
    '        {',
    '          "name": "categories",',
    '          "type": "object-list",',
    '          "columns": [',
    '            {',
    '              "name": "units"',
    '            },',
    '            {',
    '              "name": "category"',
    '            }',
    '          ],',
    '          "default": [],',
    '          "description": "Table of categories, one object per row: units (pattern of the tested units with * and ?, first matching row wins) and category (e.g. {\"units\": \"Atlas.IDE.Debugger.*\", \"' +
    'category\": \"Atlas.IDE.Debugger\"})."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "unit-without-test",',
    '      "name": "Unit with logic without a test unit",',
    '      "category": "code-smell",',
    '      "severity": "hint",',
    '      "group": "packages",',
    '      "description": "A unit under the paths of the option sources that has logic (a routine whose body is more than a single assignment; interfaces, records, enumerations, constants and plain accesso' +
    'rs do not count) but no test: no unit under tests names it in its uses clause and <Unit>.Tests does not exist. Reported at the unit head, only with a project index. Second part with the option testPro' +
    'ject (one or more test programs): a test unit with [TestFixture] that is missing in all test programs (.dpr: <Unit> in ''...'', .dproj: DCCReference) never runs. Units that stay without a test on purpos' +
    'e (operating system, network, entry point) are listed in exceptions with a reason; an exception whose unit has tests by now is reported as unnecessary. Without the option sources the rule is silent. N' +
    'o quick fix: the tests are written by hand.",',
    '      "bad": "unit Core.Strings;\ninterface\nprocedure Trim;\nimplementation\nprocedure Trim;\nbegin\n  …\nend;\nend.",',
    '      "good": "unit Core.Strings.Tests;\n[TestFixture]\nTStringsTests = class\n  [Test] procedure TrimRemovesBlanks;\nend;",',
    '      "options": [',
    '        {',
    '          "name": "sources",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Patterns of the unit files that need a test, relative to atlas.json (* and ?), e.g. Application/Source/**. Without the option the rule is silent."',
    '        },',
    '        {',
    '          "name": "tests",',
    '          "type": "string-list",',
    '          "default": [',
    '            "Tests/**"',
    '          ],',
    '          "description": "Patterns of the files with tests. A unit counts as tested when <Unit>.Tests exists or a unit here names it in uses."',
    '        },',
    '        {',
    '          "name": "testProject",',
    '          "type": "string-list",',
    '          "default": [],',
    '          "description": "Test programs (.dpr or .dproj) relative to atlas.json. A test unit with [TestFixture] that is in none of them never runs; unreadable files do not count. Without it this is no' +
    't checked."',
    '        },',
    '        {',
    '          "name": "exceptions",',
    '          "type": "object-list",',
    '          "columns": [',
    '            {',
    '              "name": "unit"',
    '            },',
    '            {',
    '              "name": "reason"',
    '            }',
    '          ],',
    '          "default": [],',
    '          "description": "Units that stay without a test on purpose, one object per row: unit and reason. An exception that has tests by now is reported."',
    '        }',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "co-change-missing",',
    '      "name": "Accompanying change missing",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "packages",',
    '      "description": "A file changed that a rule under coChange in atlas.json names with when, but no file matching then changed with it (match any: none of the patterns; match all: not every pattern)' +
    ', compared with the base of AtlasServer --check . --changed [<base>] or --diff <ref> (Git and SVN). Typical pairs: README and its translation, schema and generated documentation, contract interface an' +
    'd its version number. Patterns are globs relative to the folder of atlas.json (*, **, ?); a rename counts as a change of the new path, deleted files and files outside the folder do not count. Reported' +
    ' at the changed file A, line 1, with the missing patterns, the index of the rule (coChange[n]) and why. Without a base there is no check (a notice on stderr), and without coChange the rule is silent."' +
    ',',
    '      "bad": "// atlas.json\n\"coChange\": [{ \"when\": \"README.md\", \"then\": \"README_DE.md\" }]\n// commit changes README.md only",',
    '      "good": "// commit changes README.md and README_DE.md",',
    '      "safeFix": false',
    '    }');

implementation

end.
