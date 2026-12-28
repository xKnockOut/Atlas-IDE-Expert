/// <summary>Einstellungen der Klassenvervollständigung: Abschnitt classCompletion von atlas.json (#1834).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage; der Typ steht im Vertrag. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Semantics.ClassCompletion.Settings;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Abschnitt "classCompletion": liest und legt TClassCompletionSettings ab.</summary>
  TClassCompletionSection = record
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TClassCompletionSettings; static;
    /// <summary>Legt AValues in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    class procedure StoreIn(var ASettings: TServerSettings; const AValues: TClassCompletionSettings); static;
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'classCompletion';

{ TClassCompletionSection }

class function TClassCompletionSection.From(const ASettings: TServerSettings): TClassCompletionSettings;
begin
  Result := TConfigurationPart<TClassCompletionSettings>.Get(ASettings, cSection, TClassCompletionSettings.Default);
end;

class procedure TClassCompletionSection.StoreIn(var ASettings: TServerSettings;
  const AValues: TClassCompletionSettings);
begin
  TConfigurationPart<TClassCompletionSettings>.Put(ASettings, cSection, AValues);
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadClassCompletion(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TClassCompletionSettings;
begin
  mValues := TClassCompletionSection.From(ASettings);
  TConfigurationPart<TClassCompletionSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('bodyStubs', mValues.BodyStubs),
    TFlagOption.Create('lifecycleFirst', mValues.LifecycleFirst),
    TFlagOption.Create('blankLines', mValues.BlankLines)],
    [TChoiceOption.Create('typeComment', ['brace', 'line', 'summary', 'region', 'off'], mValues.TypeComment)], [],
    mValues);
  TClassCompletionSection.StoreIn(ASettings, mValues);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeClassCompletion(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TClassCompletionSection.StoreIn(ATarget, TClassCompletionSection.From(ASource));
end;

const
  cRegistration: TConfigurationSection =
    (Section: 'classCompletion'; Read: ReadClassCompletion; Take: TakeClassCompletion);

initialization
  TConfigurationSections.Add(cRegistration);

end.
