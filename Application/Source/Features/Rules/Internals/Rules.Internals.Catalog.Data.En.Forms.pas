/// <summary>Regeln des Teils Forms aus regelkatalog.json für den eingebetteten Regelkatalog.</summary>
/// <remarks>
/// Erzeugt von Tools/Update-RuleCatalog.ps1 aus Katalog\regelkatalog.json.
/// Nicht von Hand ändern.
/// </remarks>
unit Rules.Internals.Catalog.Data.En.Forms;

interface

const
  /// <summary>JSON-Zeilen der Regeln des Teils Forms, Regeln durch Komma getrennt.</summary>
  cCatalogLinesEnForms: array[0..178] of string = (
    '{',
    '      "id": "form-field-without-object",',
    '      "name": "Form field without object",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "A published component field of the form class has no object in the .dfm/.fmx next to the unit. After loading, the field stays nil. Fields outside published are not checked.",',
    '      "bad": "Edit1: TEdit;  // object Edit1 was deleted from the form",',
    '      "good": "// remove the field or restore the object",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "form-object-without-field",',
    '      "name": "Form object without field",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "An object of the form file has no field in the form class. Inherited objects, objects inside inline frames, unnamed components and collection items are skipped. The fix adds the ' +
    'field.",',
    '      "bad": "object Button2: TButton  // no Button2 in TForm1",',
    '      "good": "Button2: TButton;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "form-field-type-mismatch",',
    '      "name": "Form field type differs from object",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "The field type differs from the class of the object in the form file. Without source for the class in the form file, nothing is compared. The fix changes the field type.",',
    '      "bad": "Edit1: TEdit;  // object Edit1: TMaskEdit",',
    '      "good": "Edit1: TMaskEdit;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-circular-datasource",',
    '      "name": "Circular master-detail or data source link",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "MasterSource/DataSource links in the form file form a cycle (tblA → dsB → tblB → dsA → tblA). Opening the datasets recurses or never shows consistent data.",',
    '      "bad": "tblA.MasterSource = dsB; tblB.MasterSource = dsA",',
    '      "good": "tblB.MasterSource = dsA  // tblA has no master",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-master-without-fields",',
    '      "name": "Master-detail without MasterFields",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "A dataset has MasterSource but no MasterFields. The detail is not filtered and shows all records.",',
    '      "bad": "MasterSource = dsKunden",',
    '      "good": "MasterSource = dsKunden; MasterFields = ''KundenID''",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-required-field-without-control",',
    '      "name": "Required field without visible input control",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "A persistent field with Required = True is bound to no visible data-aware control (a grid without DataField counts for all fields, LiveBindings with FieldName and Control count a' +
    's well). The user cannot fill it and posting fails. If no control in the form file shows the dataset at all (data module, input in another form), the rule says nothing.",',
    '      "bad": "tblKundenName: Required = True, no TDBEdit for Name",',
    '      "good": "edName: TDBEdit; DataSource = dsKunden; DataField = ''Name''",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-control-field-type-mismatch",',
    '      "name": "Data-aware control does not fit the field type",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "The control does not suit the persistent field, e.g. TDBEdit on a TBooleanField or blob field, TDBImage on a non-graphic field.",',
    '      "bad": "edAktiv: TDBEdit; DataField = ''Aktiv''  // TBooleanField",',
    '      "good": "cbAktiv: TDBCheckBox; DataField = ''Aktiv''",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-duplicate-binding",',
    '      "name": "Two controls bound to the same field",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "Two input controls use the same DataSource and DataField. Usually a copy-and-paste error. Display controls (TDBText, TDBImage) are ignored.",',
    '      "bad": "ed1, ed2: DataSource = dsA; DataField = ''Name''",',
    '      "good": "ed1: DataField = ''Name''; ed2: DataField = ''Vorname''",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-property",',
    '      "name": "Component property violates a property rule",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "A component property in the form file does not meet a rule from dfmPropertyRules in atlas.json (class, property, condition, value). A property that is not stored counts with its ' +
    'default value; objects of the ancestor form are only reported where this form sets the value itself. The quick fix sets the value in the form file (fix: auto also with source.fixAll); the command \"Ap' +
    'ply property rules\" corrects one form, the project or the group with a preview.",',
    '      "bad": "// dfmPropertyRules: TLabel.Transparent = True\nobject Label1: TLabel\n  Caption = ''Name''\nend",',
    '      "good": "object Label1: TLabel\n  Caption = ''Name''\n  Transparent = True\nend",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "foreign-form-control-access",',
    '      "name": "Access to controls of another form",',
    '      "category": "code-smell",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "Code accesses a field of a form or frame from another unit through its global variable (Form2.Edit1.Text). This couples the units tightly; use a method or property of the form.",',
    '      "bad": "Form2.Edit1.Text := ''x'';",',
    '      "good": "Form2.Kundenname := ''x'';",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "form-resource-missing",',
    '      "name": "Form unit without {$R *.dfm}",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "forms",',
    '      "description": "A .dfm or .fmx lies next to the unit and the unit declares the class of its root object, but no {$R …} directive includes a form file: creating the form raises EResNotFound. Conv' +
    'ersely, a {$R *.dfm} or {$R Name.dfm} whose file does not exist next to the unit is reported (the compiler stops with F1026). A directive in any branch of conditional compilation counts as included. S' +
    'ilent when the form file''s class is not declared in the unit and when the rule cannot see files next to the unit. Quick fix: insert {$R *.dfm} (or {$R *.fmx}) after implementation.",',
    '      "bad": "implementation\n\nprocedure TfrmKunde.FormShow(Sender: TObject);",',
    '      "good": "implementation\n\n{$R *.dfm}\n\nprocedure TfrmKunde.FormShow(Sender: TObject);",',
    '      "compilerCodes": [',
    '        "F1026"',
    '      ],',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "form-autocreate-and-manual",',
    '      "name": "Form created automatically and by hand",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "The .dpr creates a form with Application.CreateForm, and the code also assigns TfrmX.Create(…) to the same global variable. There are then two instances; the first one stays invi' +
    'sible in memory. The automatically created forms come from the .dpr of the project the unit belongs to; when the rule can read the .dpr, the class must match the CreateForm call. Silent when the routi' +
    'ne checks the variable (Assigned, comparison with nil) or frees it before (Free, FreeAndNil, Release), for local names and for fields of the own class with the same name, and for units without a proje' +
    'ct. In the .dpr itself, a second Application.CreateForm for the same variable is reported as well (quick fix, safe: remove the second call). High confidence. Quick fix: remove the Application.CreateFo' +
    'rm line from the .dpr (the form is then only created by the code).",',
    '      "bad": "// Projekt.dpr: Application.CreateForm(TfrmBericht, frmBericht);\nfrmBericht := TfrmBericht.Create(Application);\nfrmBericht.ShowModal;",',
    '      "good": "// Projekt.dpr without CreateForm for TfrmBericht\nfrmBericht := TfrmBericht.Create(Application);\nfrmBericht.ShowModal;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "inherited-form-handler-without-inherited",',
    '      "name": "Event handler in an inherited form without inherited",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "With form inheritance, an ancestor form assigns a handler of the same name to the same event of the same component, but the handler in the descendant does not call inherited (any' +
    ' more). The IDE generates inherited; when the handler is created; once it is deleted, the logic of the ancestor is lost silently. The ancestor''s form file comes from the index (file of the class) or f' +
    'rom the units in the uses clause next to the unit; the chain follows inherited forms up to the first form with object. Handlers with a different name count as a deliberate replacement. Silent without ' +
    'the ancestor''s form file. High confidence. Quick fix: insert inherited; at the start.",',
    '      "bad": "procedure TfrmKundeBearbeiten.btnSpeichernClick(Sender: TObject);\nbegin\n  FKunde.Speichern;\nend;",',
    '      "good": "procedure TfrmKundeBearbeiten.btnSpeichernClick(Sender: TObject);\nbegin\n  inherited;\n  FKunde.Speichern;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "self-free-in-event-handler",',
    '      "name": "Form frees itself in its own event",',
    '      "category": "bug",',
    '      "severity": "error",',
    '      "group": "forms",',
    '      "description": "Free, Destroy, DisposeOf or FreeAndNil on Self, or on the global variable of the form''s own class, as a statement in an event handler of the form or one of its controls. After th' +
    'e handler returns, the VCL still accesses the object: access violation. Correct is Release, or Action := caFree in OnClose. Event handlers are the methods named in the form file and methods with a Sen' +
    'der: TObject parameter; a form is the root class of the form file with ClientWidth or ClientHeight, or a class derived directly from TForm or TCustomForm (frames and data modules have no Release). Sta' +
    'tements in anonymous methods and with blocks do not count. Silent without the form file. High confidence. Quick fix: replace Free with Release; in OnClose (var Action: TCloseAction) with Action := caF' +
    'ree.",',
    '      "bad": "procedure TfrmMeldung.btnOKClick(Sender: TObject);\nbegin\n  Free;\nend;",',
    '      "good": "procedure TfrmMeldung.btnOKClick(Sender: TObject);\nbegin\n  Release;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "sender-cast-mismatch",',
    '      "name": "Cast of Sender does not fit all bound components",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "An event handler is bound to several components, in the form file, in an inherited form or by an assignment such as Button.OnClick := Handler in the unit: a button and a menu ite' +
    'm share OnClick, for example. If the handler casts Sender to a type that one of the bound components does not have, Sender as T raises EInvalidCast when the other component fires, and T(Sender) access' +
    'es a foreign object (reported as an error). A handler on TAction.OnExecute gets the action as Sender, so Sender as TButton is always wrong there. Reported only for known bindings and known classes (ta' +
    'ble of the VCL, classes of the unit and of the index); a component from a form file has exactly its class, a component assigned in code only its declared field type. Silent after a condition that ment' +
    'ions Sender (if Sender is T, Sender = Component, if not (Sender is T) then Exit, Assert), when all bound components share the target type (TControl, TComponent, TObject), for unknown classes and witho' +
    'ut a form file or assignment; VCL only. High confidence. Quick fix: wrap the single-line statement in if Sender is T then (not safe).",',
    '      "bad": "// btnSpeichern (TButton) und mnuSpeichern (TMenuItem): OnClick = SpeichernClick\nprocedure TfrmKunde.SpeichernClick(Sender: TObject);\nbegin\n  (Sender as TButton).Enabled := False;\nen' +
    'd;",',
    '      "good": "procedure TfrmKunde.SpeichernClick(Sender: TObject);\nbegin\n  if Sender is TButton then\n    (Sender as TButton).Enabled := False;\nend;",',
    '      "safeFix": false',
    '    },',
    '{',
    '      "id": "dfm-reference-unit-missing",',
    '      "name": "Form file refers to a module whose unit is not in the uses clause",',
    '      "category": "bug",',
    '      "severity": "warning",',
    '      "group": "forms",',
    '      "description": "A property in the form file points to a component of another form, frame or data module (Connection = Form1.Connection), but the unit of that module is neither in the interface n' +
    'or in the implementation uses clause. When the form is opened, the IDE only opens the modules from the uses clause along with it; otherwise the reference stays empty and is lost when the form is saved' +
    '. At run time the VCL only resolves the reference while a module of that name exists. The module is the name of the root component (Form1, not TForm1). Its unit comes from the .dpr of the project (Uni' +
    't1 in ''Unit1.pas'' {Form1}, high confidence) or else from the index: a global variable of that name in the interface of a unit that declares its type as a class (medium confidence). Silent for referenc' +
    'es to the own form, to own components (embedded frames such as Frame11.Button1) and to modules whose unit is known neither from the .dpr nor from the index. Reported at the field of the component that' +
    ' holds the reference, otherwise at the form class; the line in the form file is shown as a related location. Quick fix: add the unit to the implementation uses clause, as the IDE offers.",',
    '      "bad": "// Unit2.dfm: Connection = Form1.Connection\nimplementation\n\n{$R *.dfm}",',
    '      "good": "// Unit2.dfm: Connection = Form1.Connection\nimplementation\n\nuses\n  Unit1;\n\n{$R *.dfm}",',
    '      "safeFix": false',
    '    }');

implementation

end.
