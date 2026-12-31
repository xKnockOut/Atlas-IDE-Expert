/// <summary>Gelesene Units der Testprojekte, nur bei Änderung neu gelesen.</summary>
/// <remarks>
/// Gelesene Units der Testprojekte: ein gemeinsamer Stand für das Fenster „Atlas-Tests“ (#1776), das Ende eines
/// Testlaufs und die Testliste für andere Module (#2644), damit jede Unit nur einmal gelesen wird. Liest eine Datei
/// nur neu, wenn sich ihre Änderungszeit geändert hat oder sie als gespeichert gemeldet wurde; nur Testunits (DUnitX
/// mit mindestens einer Fixture) behalten ihren Text, den die Suche nach veralteten Tests (#1770) braucht. Ohne IDE:
/// Text und Änderungszeit kommen über die beiden Funktionen des Konstruktors (in der IDE Puffer bzw. Platte). Nur im
/// Hauptthread; was Testing.Internals.UnitReading im Hintergrund gelesen hat, übernimmt Adopt dort.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.UnitScans;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.Text.Lines;

type
  /// <summary>Stand einer gelesenen Unit: Änderungszeit, Text (nur Testunits) und Fixtures.</summary>
  TAtlasTestUnitScan = record
    Age: TDateTime;
    IsTest: Boolean;
    Lines: TArray<string>;
    Found: TDUnitXUnit;
    /// <summary>Stand einer Unit mit der Änderungszeit AAge und den Zeilen ALines (nil, wenn sie sich nicht lesen
    /// ließ). Rechnet nur, auch im Hintergrund.</summary>
    class function Make(AAge: TDateTime; const ALines: TArray<string>): TAtlasTestUnitScan; static;
  end;

  /// <summary>Zeilen einer Datei; False, wenn sie sich nicht lesen lässt.</summary>
  TAtlasTestReadLines = TTextReadLines;
  /// <summary>Änderungszeit einer Datei; 0, wenn es sie nicht gibt.</summary>
  TAtlasTestAgeOf = reference to function(const AFileName: string): TDateTime;

  /// <summary>Gemeinsamer Stand der gelesenen Units.</summary>
  IAtlasTestUnitScans = interface
    ['{5C2F0B7E-9A41-4D0B-8E57-3B7C1D6A9F24}']
    /// <summary>AFiles sind jetzt die Dateien mit ungespeichertem Text im Editor (ersetzt die vorige Liste): Ihre
    /// Änderungszeit sagt nichts über ihn, darum liest Scan sie jedes Mal und behält sie nicht.</summary>
    procedure NoteUnsaved(const AFiles: TArray<string>);
    /// <summary>Hat AFileName nach NoteUnsaved ungespeicherten Text?</summary>
    function IsUnsaved(const AFileName: string): Boolean;
    /// <summary>Stand von AFileName, aus dem Speicher, solange die Änderungszeit gleich ist.</summary>
    function Scan(const AFileName: string): TAtlasTestUnitScan;
    /// <summary>Gemerkter Stand von AFileName, ohne die Änderungszeit zu prüfen; False ohne.</summary>
    function TryKnown(const AFileName: string; out AScan: TAtlasTestUnitScan): Boolean;
    /// <summary>Wie Scan, ein gemerkter Stand gilt aber ohne Blick auf die Platte.</summary>
    function Latest(const AFileName: string): TAtlasTestUnitScan;
    /// <summary>AFileName wurde gespeichert: beim nächsten Scan neu lesen. False, wenn die Datei nicht gelesen war.
    /// </summary>
    function Forget(const AFileName: string): Boolean;
    /// <summary>Alles beim nächsten Scan neu lesen („Neu einlesen“).</summary>
    procedure Clear;
    /// <summary>Zählt mit jedem Forget und Clear weiter: Was vorher zu lesen begann, ist danach womöglich veraltet.
    /// </summary>
    function Revision: Integer;
    /// <summary>Im Hintergrund von der Platte gelesenen Stand AScan merken; nicht für ungespeicherte Dateien.</summary>
    procedure Adopt(const AFileName: string; const AScan: TAtlasTestUnitScan);
  end;

  /// <summary>IAtlasTestUnitScans über zwei Funktionen für Text und Änderungszeit.</summary>
  TAtlasTestUnitScans = class(TInterfacedObject, IAtlasTestUnitScans)
  private
    /// <summary>Gelesene Units je Datei (Schlüssel klein).</summary>
    FScanned: TDictionary<string, TAtlasTestUnitScan>;
    /// <summary>Dateien mit ungespeichertem Text im Editor (Schlüssel klein).</summary>
    FUnsaved: TDictionary<string, Boolean>;
    FReadLines: TAtlasTestReadLines;
    FAgeOf: TAtlasTestAgeOf;
    FRevision: Integer;
  public
    /// <summary>AAgeOf: Änderungszeit; nil = die der Datei auf der Platte.</summary>
    constructor Create(const AReadLines: TAtlasTestReadLines; const AAgeOf: TAtlasTestAgeOf);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure NoteUnsaved(const AFiles: TArray<string>);
    /// <inheritdoc/>
    function IsUnsaved(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Scan(const AFileName: string): TAtlasTestUnitScan;
    /// <inheritdoc/>
    function TryKnown(const AFileName: string; out AScan: TAtlasTestUnitScan): Boolean;
    /// <inheritdoc/>
    function Latest(const AFileName: string): TAtlasTestUnitScan;
    /// <inheritdoc/>
    function Forget(const AFileName: string): Boolean;
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function Revision: Integer;
    /// <inheritdoc/>
    procedure Adopt(const AFileName: string; const AScan: TAtlasTestUnitScan);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.DataFile;

function KeyOf(const AFileName: string): string;
begin
  Result := TPathKeys.KeyOf(AFileName);
end;

{ TAtlasTestUnitScan }

class function TAtlasTestUnitScan.Make(AAge: TDateTime; const ALines: TArray<string>): TAtlasTestUnitScan;
begin
  Result := Default(TAtlasTestUnitScan);
  Result.Age := AAge;
  if not TDUnitXSource.UsesDUnitX(ALines) then
  begin
    Exit;
  end;
  Result.Found := TDUnitXSource.Scan(ALines);
  Result.IsTest := Length(Result.Found.Fixtures) > 0;
  if Result.IsTest then
  begin
    // Nur Testunits behalten ihren Text (veraltete Tests); andere Units merken sich nur die Zeit.
    Result.Lines := ALines;
  end;
end;

{ TAtlasTestUnitScans }

constructor TAtlasTestUnitScans.Create(const AReadLines: TAtlasTestReadLines; const AAgeOf: TAtlasTestAgeOf);
begin
  inherited Create;
  FReadLines := AReadLines;
  FAgeOf := AAgeOf;
  FScanned := TDictionary<string, TAtlasTestUnitScan>.Create;
  FUnsaved := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasTestUnitScans.Destroy;
begin
  FUnsaved.Free;
  FScanned.Free;
  FReadLines := nil;
  FAgeOf := nil;
  inherited Destroy;
end;

procedure TAtlasTestUnitScans.NoteUnsaved(const AFiles: TArray<string>);
var
  mFileName: string;
begin
  FUnsaved.Clear;
  for mFileName in AFiles do
  begin
    FUnsaved.AddOrSetValue(KeyOf(mFileName), True);
    FScanned.Remove(KeyOf(mFileName));
  end;
end;

function TAtlasTestUnitScans.IsUnsaved(const AFileName: string): Boolean;
begin
  Result := FUnsaved.ContainsKey(KeyOf(AFileName));
end;

function TAtlasTestUnitScans.Scan(const AFileName: string): TAtlasTestUnitScan;
var
  mAge: TDateTime;
  mKnown: TAtlasTestUnitScan;
  mLines: TArray<string>;
begin
  // Ohne eigene Funktion: Änderungszeit auf der Platte, 0 ohne Datei.
  if Assigned(FAgeOf) then
  begin
    mAge := FAgeOf(AFileName);
  end
  else
  begin
    mAge := TAtlasDataFile.ChangedOn(AFileName);
  end;
  if FScanned.TryGetValue(KeyOf(AFileName), mKnown) and (mKnown.Age = mAge) then
  begin
    Result := mKnown;
    Exit;
  end;
  if not FReadLines(AFileName, mLines) then
  begin
    mLines := nil;
  end;
  Result := TAtlasTestUnitScan.Make(mAge, mLines);
  Adopt(AFileName, Result);
end;

function TAtlasTestUnitScans.TryKnown(const AFileName: string; out AScan: TAtlasTestUnitScan): Boolean;
begin
  Result := FScanned.TryGetValue(KeyOf(AFileName), AScan);
end;

function TAtlasTestUnitScans.Latest(const AFileName: string): TAtlasTestUnitScan;
begin
  if not TryKnown(AFileName, Result) then
  begin
    Result := Scan(AFileName);
  end;
end;

procedure TAtlasTestUnitScans.Adopt(const AFileName: string; const AScan: TAtlasTestUnitScan);
begin
  if not IsUnsaved(AFileName) then
  begin
    FScanned.AddOrSetValue(KeyOf(AFileName), AScan);
  end;
end;

function TAtlasTestUnitScans.Forget(const AFileName: string): Boolean;
begin
  Inc(FRevision);
  Result := FScanned.ContainsKey(KeyOf(AFileName));
  if Result then
  begin
    FScanned.Remove(KeyOf(AFileName));
  end;
end;

procedure TAtlasTestUnitScans.Clear;
begin
  Inc(FRevision);
  FScanned.Clear;
end;

function TAtlasTestUnitScans.Revision: Integer;
begin
  Result := FRevision;
end;

end.
