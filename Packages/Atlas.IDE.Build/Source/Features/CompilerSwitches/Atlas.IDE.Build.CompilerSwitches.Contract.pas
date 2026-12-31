/// <summary>Vertrag des Fensters „Compiler-Schalter“ zwischen Kern und IDE-Seite: Zeilen, Ansicht, Entprellung und
/// Logik.</summary>
/// <remarks>
/// Fenster „Compiler-Schalter“ (#558): Vertrag zwischen dem Kern (Atlas.IDE.Build.CompilerSwitches.Providers.View:
/// Antwort lesen, Cursor entprellen) und der IDE-Seite (Hosting). Zeilen je Abschnitt mit Wert, Stand der .dproj,
/// Abweichung und Herkunft.</remarks>
unit Atlas.IDE.Build.CompilerSwitches.Contract;

interface

uses
  System.JSON;

type
  {$SCOPEDENUMS ON}
  TAtlasSwitchSection = (Switches, Messages, Defines, Target);
  TAtlasSwitchOriginKind = (Default, Project, Directive, Include);
  {$SCOPEDENUMS OFF}

  TAtlasSwitchRow = record
    Section: TAtlasSwitchSection;
    /// <summary>"R", "HINTS", Bezeichner einer Warnung, Symbol bzw. "platform"/"configuration" im Ziel.</summary>
    Name: string;
    /// <summary>"RANGECHECKS", "ALIGN"; '' sonst.</summary>
    LongName: string;
    /// <summary>"+", "-", "8", "ON", "OFF", "ERROR"; Plattform bzw. Konfiguration im Ziel; '' bei Symbolen.</summary>
    Value: string;
    ProjectValue: string;
    Deviates: Boolean;
    Kind: TAtlasSwitchOriginKind;
    /// <summary>Eigenschaft der .dproj, Direktive ("{$R-}") bzw. Herkunft eines Symbols.</summary>
    OriginText: string;
    FileName: string;
    /// <summary>Zeile der Direktive, 0-basiert; -1 ohne.</summary>
    Line: Integer;
    /// <summary>Datei und Zeile bekannt: Doppelklick springt zur Direktive.</summary>
    function CanJump: Boolean;
    /// <summary>Wert aus der .dproj: Doppelklick öffnet die Projektoptionen.</summary>
    function FromProject: Boolean;
  end;

  TAtlasSwitchRows = TArray<TAtlasSwitchRow>;

  TAtlasCompilerSwitchView = record
    Configuration: string;
    Platform: string;
    HasProject: Boolean;
    /// <summary>Nur Abweichungen von der .dproj („R− Q− HINTS OFF“); '' ohne.</summary>
    Summary: string;
    Rows: TAtlasSwitchRows;
    /// <summary>Zeilen, die von der .dproj abweichen.</summary>
    function Deviations: TAtlasSwitchRows;
  end;

  /// <summary>Entprellt die Cursorbewegung. Zeiten in ms (GetTickCount64).</summary>
  IAtlasSwitchFollow = interface
    ['{BE4C6080-841B-4A26-A6D7-EAB76B0A6256}']
    /// <summary>Cursor an AFileName, ALine, ACharacter um ANow; True, wenn er sich bewegt hat.</summary>
    function Moved(const AFileName: string; ALine, ACharacter: Integer; ANow: UInt64): Boolean;
    /// <summary>Seit der Wartezeit ruhig und noch nicht abgefragt: True und ab dann nicht mehr fällig.</summary>
    function Due(ANow: UInt64): Boolean;
    /// <summary>Beim nächsten Due sofort abfragen (Fenster geöffnet, Einstellung geändert).</summary>
    procedure Invalidate;
    /// <summary>Datei der zuletzt gemeldeten Cursorposition.</summary>
    function GetFileName: string;
    /// <summary>Zeile der zuletzt gemeldeten Cursorposition (-1 ohne Position).</summary>
    function GetLine: Integer;
    /// <summary>Spalte der zuletzt gemeldeten Cursorposition (-1 ohne Position).</summary>
    function GetCharacter: Integer;
    /// <summary>Datei der zuletzt gemeldeten Cursorposition.</summary>
    property FileName: string read GetFileName;
    /// <summary>Zeile der zuletzt gemeldeten Cursorposition (-1 ohne Position).</summary>
    property Line: Integer read GetLine;
    /// <summary>Spalte der zuletzt gemeldeten Cursorposition (-1 ohne Position).</summary>
    property Character: Integer read GetCharacter;
  end;

  /// <summary>Was die IDE-Seite vom Kern bekommt; setzt die Shell.</summary>
  IAtlasCompilerSwitchesLogic = interface
    ['{6A2942D9-60E1-464D-80EE-A82733705CC6}']
    /// <summary>Neue Entprellung der Cursorbewegung, noch ohne Position.</summary>
    function NewFollow: IAtlasSwitchFollow;
    /// <summary>Antwort von atlas/compilerSwitches lesen; False bei null oder unlesbarer Antwort. Läuft auch im
    /// Hintergrund-Thread.</summary>
    function Read(const AValue: TJSONValue; out AView: TAtlasCompilerSwitchView): Boolean;
  end;

implementation

{ TAtlasSwitchRow }


function TAtlasSwitchRow.CanJump: Boolean;
begin
  Result := (FileName <> '') and (Line >= 0) and
    ((Kind = TAtlasSwitchOriginKind.Directive) or (Kind = TAtlasSwitchOriginKind.Include));
end;

function TAtlasSwitchRow.FromProject: Boolean;
begin
  Result := Kind = TAtlasSwitchOriginKind.Project;
end;

{ TAtlasCompilerSwitchView }

function TAtlasCompilerSwitchView.Deviations: TAtlasSwitchRows;
var
  mRow: TAtlasSwitchRow;
begin
  Result := nil;
  for mRow in Rows do
  begin
    if mRow.Deviates then
    begin
      Result := Result + [mRow];
    end;
  end;
end;

end.
