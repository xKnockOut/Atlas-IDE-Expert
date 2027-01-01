/// <summary>Abschnitte der Module im Optionsdialog: je Optionsseite ein eigener Abschnitt.</summary>
/// <remarks>
/// Abschnitte der Module im Optionsdialog (#1455):
/// Ein Modul meldet einen IAtlasSettingsSectionProvider über seinen Scope an
/// (GScope.Provide); jede Optionsseite holt sich daraus ihren eigenen Abschnitt
/// (IAtlasSettingsSection), so dass zwei Seiten nie dieselben Steuerelemente
/// teilen. Ein Modul mit Einstellungen auf mehreren Reitern meldet je Reiter
/// einen Anbieter an. Die Optionsseite von Base baut den Abschnitt in den
/// Reiter AreaId: eine Seite (x-page des Schemas, z. B. „Compiler“) oder ein
/// Bereich (x-area, z. B. „issues“). Fehlt der Reiter, entsteht er hinter den
/// Reitern von Base mit der Beschriftung aus dem Katalog. Die Seite zeigt nur
/// die Einstellungen von Base und der angemeldeten Module (#1455); fehlt ein
/// Modul, fehlen seine Einstellungen. Die Bausteine der Seite
/// (IAtlasSettingsSectionHost, Atlas.Plugin.Settings.Contract.SectionHost):
/// Schalter, Zahl, Text, Tastenkürzel und Auswahl
/// hängen an einem Schlüssel: Base liest und schreibt sie selbst. Eigene
/// Elemente (AddOwn…) und eigene Zeilen (Tabellen, Knöpfe) füllt das Modul;
/// deren Schlüssel liest und schreibt es in Load und Save über
/// IAtlasSettingsValues. Alle Werte bleiben in der einen
/// Ablage von Base; fehlt das Modul, bleiben sie unverändert erhalten.
/// Gebundene Felder schreibt die Seite vor Save; ein Abschnitt darf einen
/// Wert in Save anders schreiben (z. B. ungekürzt oder geordnet).
/// Die Bausteine sind VCL-Steuerelemente, die das Modul selbst anordnet; Base und Module teilen dieselbe VCL.
/// Der Vertrag nennt sie als TComponent (System.Classes), damit er kein Framework einbindet: Der Abschnitt
/// wandelt sie mit as in die genannte Klasse (TCheckBox, TCustomEdit, TWinControl …). Klassen aus
/// Atlas-Packages gehen nie über die Package-Grenze.</remarks>
unit Atlas.IDE.Base.Foundation.SettingsSections;

interface

uses
  System.Classes,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Plugin.Settings.Contract.Store;

type
  /// <summary>Abschnitt eines Moduls im Optionsdialog, je Seite ein eigener. Die Seite ruft Build einmal, danach
  /// Load, Save, WindowReady und Show beliebig oft und zuletzt Close; nach Close nie wieder (auch nicht, wenn das
  /// Modul vorher abgemeldet wird).</summary>
  IAtlasSettingsSection = interface
    ['{91C21CB1-3374-4185-AD4F-F6BAEF7A1C4C}']
    /// <summary>Id des Moduls (TAtlasModuleInfo.Id).</summary>
    function OwnerId: string;
    /// <summary>Reiter der Optionsseite: Seite (x-page, z. B. „Compiler“) oder Bereich (x-area, z. B. „issues“).
    /// </summary>
    function AreaId: string;
    /// <summary>Legt die Zeilen des Abschnitts über AHost an.</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost);
    /// <summary>Werte der eigenen Zeilen aus AValues zeigen (gebundene Felder lädt die Seite selbst).</summary>
    procedure Load(const AValues: IAtlasSettingsValues);
    /// <summary>Werte der eigenen Zeilen nach AValues schreiben.</summary>
    procedure Save(const AValues: IAtlasSettingsValues);
    /// <summary>Die Seite hat jetzt ein Fenster: Listen füllen, die ListReady vorher abgelehnt hat.</summary>
    procedure WindowReady;
    /// <summary>„Einstellung zeigen“ mit Vorgabe (z. B. „zuordnen …“ mit dem Projekt): AKey ist die Einstellung,
    /// AArgument die Vorgabe. False, wenn AKey nicht zum Abschnitt gehört.</summary>
    function Show(const AKey, AArgument: string): Boolean;
    /// <summary>Die Seite schließt oder das Modul geht: eigene Steuerelemente und Ereignisse lösen.</summary>
    procedure Close;
  end;

  /// <summary>Beitrag zu einem anderen Modul (#1903, Regel X): Ein Abschnitt, der auch dieses Interface hat, erscheint
  /// nicht im Knoten seines Besitzers (OwnerId), sondern im Knoten des Moduls, das HostContract bereitstellt (z. B.
  /// der Dienst der Versionsverwaltung); AreaId ist ein Bereich dieses Gastgebers. Bauen, Laden und Speichern bleiben
  /// beim Besitzer. Stellt kein Modul HostContract bereit, baut die Seite den Abschnitt nicht; die Werte bleiben
  /// gespeichert. So kennt kein Modul den Namen eines anderen (Regel 9).</summary>
  IAtlasSettingsContribution = interface
    /// <summary>Vertrag, den der Besitzer der Werte bereitstellen muss; ohne ihn baut die Seite den Abschnitt
    /// nicht.</summary>
    ['{1B1A5EAF-21BB-4DFC-A2A4-4629F59F096E}']
    function HostContract: TGUID;
  end;

  /// <summary>Was ein Modul für den Optionsdialog anmeldet (GScope.Provide): je Seite ein neuer Abschnitt.
  /// </summary>
  IAtlasSettingsSectionProvider = interface
    /// <summary>Neuer Abschnitt für eine Optionsseite.</summary>
    ['{3B0E5C27-6F1D-4A8E-B9C2-7D45E1A0F836}']
    function CreateSection: IAtlasSettingsSection;
  end;

  /// <summary>Dialogklasse mit Regel-Editor; das Modul Prüfregeln stellt sie bereit (#1755), der Aufrufer fragt
  /// laufende Module bei jedem Öffnen. Die Klasse erbt von TAtlasProjectSettingsDialog
  /// (Atlas.Vcl.Options.FileDialog); Base prüft das und nimmt sonst seinen eigenen Dialog.</summary>
  IAtlasSettingsDialogProvider = interface
    /// <summary>Klasse des Dialogs für die Projektoptionen.</summary>
    ['{8E3B6A15-4C72-4D9E-B1F8-2A7D05C6E934}']
    function DialogClass: TComponentClass;
  end;

implementation

end.
