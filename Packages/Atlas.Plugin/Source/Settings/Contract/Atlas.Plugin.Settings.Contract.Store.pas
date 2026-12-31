/// <summary>Verträge der Einstellungen: Ablage nach Namen und Werte nach Schlüssel.</summary>
/// <remarks>
/// Die Einstellungen aller Module bleiben zentral (#1455): eine Ablage, ein Optionsdialog, Export, Import und
/// Zurücksetzen; die Verträge dazu liegen in Atlas.Plugin.
/// Was nur ein Modul liest, trägt TAtlasPluginSettings nach Namen mit (Atlas.Plugin.Settings.ModuleValues).
/// </remarks>
unit Atlas.Plugin.Settings.Contract.Store;

interface

uses
  System.SysUtils;

const
  /// <summary>Registry-Schlüssel der Plugin-Einstellungen unter HKCU (#227).</summary>
  cAtlasRegistryKey = 'Software\Atlas\IdePlugin';

type
  /// <summary>Werte der angemeldeten Schlüssel. Ohne gespeicherten oder mit ungültigem Wert gilt die Vorgabe des
  /// Teils. Lesen oder Schreiben eines nicht angemeldeten Schlüssels oder in falscher Art: EAtlasSettingsKey.</summary>
  IAtlasSettingsValues = interface
    ['{9EF3C422-18D4-4A32-823A-5898F816B678}']
    /// <summary>Steht unter AKey ein gespeicherter Wert (gleich, ob angemeldet)?</summary>
    function Contains(const AKey: string): Boolean;
    /// <summary>Wahrheitswert unter AKey; ohne gültigen Wert die Vorgabe.</summary>
    function ReadBoolean(const AKey: string): Boolean;
    /// <summary>Zahl unter AKey; ohne gültigen Wert die Vorgabe.</summary>
    function ReadInteger(const AKey: string): Integer;
    /// <summary>Text unter AKey; ohne Wert die Vorgabe.</summary>
    function ReadString(const AKey: string): string;
    /// <summary>Wahrheitswert unter AKey speichern.</summary>
    procedure WriteBoolean(const AKey: string; AValue: Boolean);
    /// <summary>Zahl schreiben, auf Minimum und Maximum des Schlüssels begrenzt.</summary>
    procedure WriteInteger(const AKey: string; AValue: Integer);
    /// <summary>Text unter AKey speichern.</summary>
    procedure WriteString(const AKey, AValue: string);
    /// <summary>Gespeicherten Wert entfernen; danach gilt die Vorgabe.</summary>
    procedure Reset(const AKey: string);
    /// <summary>Alle gespeicherten Schlüssel, auch die fremder und fehlender Module, sortiert.</summary>
    function StoredKeys: TArray<string>;
  end;

  /// <summary>Zugriff auf einen nicht angemeldeten Schlüssel oder in falscher Art.</summary>
  EAtlasSettingsKey = class(Exception);

  /// <summary>Ablage für Einstellungen; Werte als ganze Zahlen (Wahrheitswerte 0/1).</summary>
  IAtlasSettingsStore = interface
    ['{4C8E2A17-9B3D-4F61-A5E2-7D0C1B9F3E84}']
    /// <summary>Zahl unter AName; ADefault ohne Wert.</summary>
    function ReadInteger(const AName: string; ADefault: Integer): Integer;
    /// <summary>Zahl AValue unter AName speichern.</summary>
    procedure WriteInteger(const AName: string; AValue: Integer);
    /// <summary>Text unter AName; ADefault ohne Wert.</summary>
    function ReadString(const AName, ADefault: string): string;
    /// <summary>Text AValue unter AName speichern.</summary>
    procedure WriteString(const AName, AValue: string);
  end;

  /// <summary>Ablage, die gespeicherte Namen kennt und entfernen kann (#1280): Grundlage der Übernahme umbenannter
  /// Einstellungen (x-renamedFrom im Plugin-Katalog).</summary>
  IAtlasSettingsNames = interface
    ['{6B2E9D41-7C3A-4F85-B1D6-0A8E5C2F9B73}']
    /// <summary>Steht unter AName ein Wert (gleich welcher Art)?</summary>
    function Contains(const AName: string): Boolean;
    /// <summary>Wert unter AName entfernen; ohne Wert nichts.</summary>
    procedure Remove(const AName: string);
  end;

implementation

end.
