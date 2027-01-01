/// <summary>Regel-Editor eines Moduls im Dialog der Einstellungsdateien.</summary>
/// <remarks>
/// Der Dialog über atlas.json und die globalen Einstellungen gehört Base; "rules" zeigt er ohne Modul als JSON-Text.
/// Das Modul Prüfregeln (#1755) stellt dafür einen IAtlasRuleEditorProvider bereit: Der Dialog holt sich daraus je
/// Öffnen einen eigenen Regel-Editor und fragt laufende Module jedes Mal neu. Über die Package-Grenze gehen nur
/// Interfaces und Texte. Steuerelemente nennt der Vertrag wie Atlas.IDE.Base.Foundation.SettingsSections als
/// TComponent, damit er kein Framework einbindet: Base und Module teilen dieselbe VCL, der Empfänger wandelt sie mit
/// as in TWinControl. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Foundation.RuleEditor;

interface

uses
  System.Classes;

type
  /// <summary>Was der Regel-Editor vom Dialog braucht.</summary>
  IAtlasRuleEditorHost = interface
    ['{2D7E1C58-9B34-4F60-A1D3-6C0F8E5B2A97}']
    /// <summary>Bearbeitete Einstellungsdatei.</summary>
    function ConfigFile: string;
    /// <summary>Wert unter APath ("rules.&lt;id&gt;") auf AJson setzen; '' entfernt ihn. Kommentare und andere Regeln
    /// bleiben.</summary>
    procedure WriteRule(const APath, AJson: string);
    /// <summary>Der Benutzer hat Regeln geändert: Zustand des Felds nachführen.</summary>
    procedure RulesChanged;
    /// <summary>Der Regel-Editor ist gewachsen oder geschrumpft: Felder darunter verschieben (#1296).</summary>
    procedure EditorResized;
  end;

  /// <summary>Platz des Regel-Editors auf der Seite, in Pixeln.</summary>
  TAtlasRuleEditorPlace = record
    Left: Integer;
    Top: Integer;
    Width: Integer;
    Height: Integer;
  end;

  /// <summary>Regel-Editor eines Dialogs. Die Werte bleiben über die Seiten hinweg, das Steuerelement entsteht je
  /// Seite neu; nach Close ruft der Dialog nichts mehr.</summary>
  IAtlasRuleEditorPart = interface
    ['{C41B9F06-7A2D-4E83-B5F1-0E9D3C6A8B72}']
    /// <summary>Kennungen der Regelgruppen für den Seitenbaum.</summary>
    function Groups: TArray<string>;
    /// <summary>Beschriftung der Gruppe AGroup in der Sprache der Oberfläche.</summary>
    function GroupCaption(const AGroup: string): string;
    /// <summary>Wert von "rules" der Datei und der anderen Ebene (im Projekt die globale Datei, sonst '').</summary>
    procedure SetValues(const ARulesJson, AGlobalRulesJson: string);
    /// <summary>"rules" ist zurückgesetzt; die andere Ebene bleibt.</summary>
    procedure ResetValues;
    /// <summary>Regelkatalog des Servers als JSON-Text; '' ohne.</summary>
    procedure SetCatalog(const AJson: string);
    /// <summary>Steuerelement in AParent am Platz APlace anlegen, mit AGroup nur diese Gruppe; AParent besitzt es.
    /// </summary>
    function Build(AParent: TComponent; const APlace: TAtlasRuleEditorPlace; const AGroup: string): TComponent;
    /// <summary>Der Dialog hat das Steuerelement freigegeben.</summary>
    procedure Cleared;
    /// <summary>Gruppe der Regel AId; False ohne Katalog oder ohne die Regel.</summary>
    function FindGroup(const AId: string; out AGroup: string): Boolean;
    /// <summary>Regel AId im gezeigten Steuerelement markieren; False ohne sie.</summary>
    function SelectRule(const AId: string): Boolean;
    /// <summary>Der Dialog schließt: Steuerelement und Dialog loslassen.</summary>
    procedure Close;
  end;

  /// <summary>Regel-Editor eines Moduls; der Aufrufer fragt laufende Module bei jedem Öffnen.</summary>
  IAtlasRuleEditorProvider = interface
    ['{F8A35D1E-46C7-4B92-8E0A-73B1D9C2E654}']
    /// <summary>Neuer Regel-Editor für den Dialog AHost; AHost lebt bis Close.</summary>
    function CreatePart(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart;
  end;

implementation

end.
