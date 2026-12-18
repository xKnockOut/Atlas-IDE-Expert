/// <summary>Texte des Steckbriefs eines Tests auf Deutsch und Englisch.</summary>
/// <remarks>
/// Texte des Steckbriefs eines Tests (#2627) auf Deutsch und Englisch: Befehl, Zeilen der Meldungsansicht und
/// Hinweise. Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu.</remarks>
unit Atlas.IDE.Tests.Testing.TestProfileTexts;

interface

uses
  Atlas.IDE.Tests.Testing.TestProfile;

{$SCOPEDENUMS ON}

type
  TAtlasTestProfileTextId = (
    // Befehl „Was läuft durch diesen Test?“ und sein Hinweis in der Palette.
    CommandCaption, CommandHint,
    // Überschrift (Test, Tiefe), Zeile je Unit (eine bzw. mehrere Methoden), Zeile je Methode (direkt bzw. über
    // andere Ebene), „… weitere“, Summe, Marke „breit“, leerer Steckbrief.
    Title, UnitOne, UnitMany, MethodDeep, More, Summary, Wide, Empty,
    // Hinweise: statisch ermittelt, Grenze erreicht.
    StaticHint, Limits,
    // Meldungen ohne Antwort: keine Datei, kein Server, läuft, keine Methode, keine Antwort.
    NoFile, NoServer, Running, NotFound, Failed,
    // Beschriftung der Zahl tests.profile.wideUnits.
    SettingsWideUnits);

  TAtlasTestProfileStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasTestProfileTextId): string; static;
    /// <summary>Text AId in der aktuellen Sprache, mit AArgs formatiert.</summary>
    class function Fmt(AId: TAtlasTestProfileTextId; const AArgs: array of const): string; static;
    /// <summary>Zeile der Unit: Name und Zahl der Methoden.</summary>
    class function UnitLine(const AUnit: TAtlasTestProfileUnit): string; static;
    /// <summary>Zeile der Methode, eingerückt; ab Ebene 2 mit der Ebene.</summary>
    class function MethodLine(const AMethod: TAtlasTestProfileMethod): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasTestProfileTextId] of string = (
    ('Was läuft durch diesen Test?',
     'Zeigt, welche Units und Methoden die Testmethode an der Schreibmarke erreicht (statisch, ohne Lauf).',
     'Was läuft durch %s? (statisch, Tiefe %d)',
     '%s: 1 Methode',
     '%s: %d Methoden',
     '  %s (Ebene %d)',
     '  … und %d weitere',
     '%d Units, %d Methoden berührt.',
     'Breit: Der Test berührt %d Units (Schwelle %d), eher ein Integrationstest als ein schmaler Unit-Test.',
     'Der Test ruft keinen Code der Anwendung auf (bis Tiefe %d).',
     'Statisch ermittelt: Über virtuelle Methoden und Interfaces zählt die Analyse auch, was nicht läuft. ' +
       'Testunits, RTL und VCL zählen nicht.',
     'Die Analyse stieß an eine Grenze (Zahl der Methoden oder Zeit): Es können Methoden fehlen.',
     'Kein Quelltext (.pas) im oberen Editor.',
     'Der Atlas-Server läuft nicht.',
     'Steckbrief des Tests wird ermittelt …',
     'An der Schreibmarke steht keine Methode mit Rumpf.',
     'Der Steckbrief des Tests konnte nicht ermittelt werden (keine Antwort des Servers).',
     'Test gilt als breit ab Units'),
    ('What runs through this test?',
     'Shows which units and methods the test method at the caret reaches (static, without a run).',
     'What runs through %s? (static, depth %d)',
     '%s: 1 method',
     '%s: %d methods',
     '  %s (level %d)',
     '  … and %d more',
     '%d units, %d methods touched.',
     'Wide: the test touches %d units (threshold %d), more an integration test than a narrow unit test.',
     'The test calls no application code (up to depth %d).',
     'Determined statically: through virtual methods and interfaces the analysis also counts what does not run. ' +
       'Test units, RTL and VCL do not count.',
     'The analysis hit a limit (number of methods or time): methods may be missing.',
     'No source (.pas) in the top editor.',
     'The Atlas server is not running.',
     'Working out the test profile …',
     'There is no method with a body at the caret.',
     'The test profile could not be determined (no answer from the server).',
     'Test counts as wide from units'));

{ TAtlasTestProfileStrings }

class function TAtlasTestProfileStrings.Text(AId: TAtlasTestProfileTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasTestProfileStrings.Fmt(AId: TAtlasTestProfileTextId; const AArgs: array of const): string;
begin
  Result := Format(Text(AId), AArgs);
end;

class function TAtlasTestProfileStrings.UnitLine(const AUnit: TAtlasTestProfileUnit): string;
begin
  if Length(AUnit.Methods) = 1 then
  begin
    Result := Fmt(TAtlasTestProfileTextId.UnitOne, [AUnit.UnitName]);
  end
  else
  begin
    Result := Fmt(TAtlasTestProfileTextId.UnitMany, [AUnit.UnitName, Length(AUnit.Methods)]);
  end;
end;

class function TAtlasTestProfileStrings.MethodLine(const AMethod: TAtlasTestProfileMethod): string;
begin
  if AMethod.Level > 1 then
  begin
    Result := Fmt(TAtlasTestProfileTextId.MethodDeep, [AMethod.Name, AMethod.Level]);
  end
  else
  begin
    Result := '  ' + AMethod.Name;
  end;
end;

end.
