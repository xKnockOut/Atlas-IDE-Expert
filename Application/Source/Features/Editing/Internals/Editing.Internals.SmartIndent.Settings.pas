/// <summary>Einstellungen der Einrückung beim Tippen: Abschnitt smartIndent von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Typ, Vorgaben, Leser und Schichtung des Abschnitts. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Editing.Internals.SmartIndent.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Einrückung beim Tippen ("smartIndent", #1827).</summary>
  TSmartIndentSettings = record
    /// <summary>Hauptschalter; aus wirkt keiner der Teile.</summary>
    Enabled: Boolean;
    /// <summary>Neue Zeile nach Enter nach der Blockstruktur einrücken (#1828).</summary>
    AfterEnter: Boolean;
    /// <summary>end, until, finally, except und else in der Zeile davor zurückrücken (#1829).</summary>
    OutdentClosers: Boolean;
    /// <summary>String beim Umbruch schließen und mit + verbinden (#1831).</summary>
    SplitStrings: Boolean;
    /// <summary>Einrückung der Fortsetzung: "indent" (eine Ebene) oder "align" (ausgerichtet).</summary>
    SplitStringsIndent: string;
    /// <summary>Neue Zeile hinter then, else und do: "indent" (eine Ebene tiefer), "keep" (Spalte der Anweisung)
    /// oder "auto" (Stil der Datei, #3320).</summary>
    AfterThenDo: string;
    /// <summary>Vorgaben: eingeschaltet, nach Enter einrücken, schließende Wörter ausrücken, Zeichenketten teilen mit
    /// Einzug "indent", nach then/do "auto".</summary>
    class function Default: TSmartIndentSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TSmartIndentSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'smartIndent';

{ TSmartIndentSettings }

class function TSmartIndentSettings.Default: TSmartIndentSettings;
begin
  Result.Enabled := True;
  Result.AfterEnter := True;
  Result.OutdentClosers := True;
  Result.SplitStrings := True;
  Result.SplitStringsIndent := 'indent';
  Result.AfterThenDo := 'auto';
end;

class function TSmartIndentSettings.From(const ASettings: TServerSettings): TSmartIndentSettings;
begin
  Result := TConfigurationPart<TSmartIndentSettings>.Get(ASettings, cSection, TSmartIndentSettings.Default);
end;

procedure TSmartIndentSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TSmartIndentSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadSmartIndent(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TSmartIndentSettings;
begin
  mValues := TSmartIndentSettings.From(ASettings);
  TConfigurationPart<TSmartIndentSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('enabled', mValues.Enabled),
    TFlagOption.Create('afterEnter', mValues.AfterEnter),
    TFlagOption.Create('outdentClosers', mValues.OutdentClosers),
    TFlagOption.Create('splitStrings', mValues.SplitStrings)],
    [TChoiceOption.Create('splitStringsIndent', ['indent', 'align'], mValues.SplitStringsIndent),
    TChoiceOption.Create('afterThenDo', ['indent', 'keep', 'auto'], mValues.AfterThenDo)], [], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeSmartIndent(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TSmartIndentSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'smartIndent'; Read: ReadSmartIndent; Take: TakeSmartIndent);

initialization
  TConfigurationSections.Add(cRegistration);

end.
