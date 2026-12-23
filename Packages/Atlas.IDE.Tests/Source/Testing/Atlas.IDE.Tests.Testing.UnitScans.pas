/// <summary>Gelesene Units eines Testprojekts für das Fenster „Atlas-Tests“, nur bei Änderung neu gelesen.</summary>
/// <remarks>
/// Gelesene Units eines Testprojekts für das Fenster „Atlas-Tests“ (#1776): liest
/// eine Datei nur neu, wenn sich ihre Änderungszeit geändert hat oder sie als
/// gespeichert gemeldet wurde; nur Testunits (DUnitX mit mindestens einer
/// Fixture) behalten ihren Text, den die Suche nach veralteten Tests (#1770)
/// braucht. Ohne IDE: Text und Änderungszeit kommen über die beiden
/// Funktionen des Konstruktors (in der IDE Puffer bzw. Platte). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.UnitScans;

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
  end;

  /// <summary>Zeilen einer Datei; False, wenn sie sich nicht lesen lässt.</summary>
  TAtlasTestReadLines = TTextReadLines;
  /// <summary>Änderungszeit einer Datei; 0, wenn es sie nicht gibt.</summary>
  TAtlasTestAgeOf = reference to function(const AFileName: string): TDateTime;

  TAtlasTestUnitScans = class
  private
    /// <summary>Gelesene Units je Datei (Schlüssel klein).</summary>
    FScanned: TDictionary<string, TAtlasTestUnitScan>;
    /// <summary>Dateien mit ungespeichertem Text im Editor (Schlüssel klein).</summary>
    FUnsaved: TDictionary<string, Boolean>;
    FReadLines: TAtlasTestReadLines;
    FAgeOf: TAtlasTestAgeOf;
  public
    /// <summary>AAgeOf: Änderungszeit; nil = die der Datei auf der Platte.</summary>
    constructor Create(const AReadLines: TAtlasTestReadLines; const AAgeOf: TAtlasTestAgeOf);
    destructor Destroy; override;
    /// <summary>AFiles sind jetzt die Dateien mit ungespeichertem Text im Editor (ersetzt die vorige Liste): Ihre
    /// Änderungszeit sagt nichts über ihn, darum liest Scan sie jedes Mal und behält sie nicht.</summary>
    procedure NoteUnsaved(const AFiles: TArray<string>);
    /// <summary>Stand von AFileName, aus dem Speicher, solange die Änderungszeit gleich ist.</summary>
    function Scan(const AFileName: string): TAtlasTestUnitScan;
    /// <summary>AFileName wurde gespeichert: beim nächsten Scan neu lesen. False, wenn die Datei nicht gelesen war
    /// (gehört nicht zum gezeigten Testprojekt).</summary>
    function Forget(const AFileName: string): Boolean;
    /// <summary>Alles beim nächsten Scan neu lesen („Neu einlesen“).</summary>
    procedure Clear;
  end;

implementation

uses
  Atlas.Plugin.Files.DataFile;

function KeyOf(const AFileName: string): string;
begin
  Result := AnsiLowerCase(AFileName);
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
    Forget(mFileName);
  end;
end;

function TAtlasTestUnitScans.Scan(const AFileName: string): TAtlasTestUnitScan;
var
  mAge: TDateTime;
  mKnown: TAtlasTestUnitScan;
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
  Result := Default(TAtlasTestUnitScan);
  Result.Age := mAge;
  if FReadLines(AFileName, Result.Lines) and TDUnitXSource.UsesDUnitX(Result.Lines) then
  begin
    Result.Found := TDUnitXSource.Scan(Result.Lines);
    Result.IsTest := Length(Result.Found.Fixtures) > 0;
  end;
  if not Result.IsTest then
  begin
    // Nur Testunits behalten ihren Text (veraltete Tests); andere Units merken sich nur die Zeit.
    Result.Lines := nil;
  end;
  if not FUnsaved.ContainsKey(KeyOf(AFileName)) then
  begin
    FScanned.AddOrSetValue(KeyOf(AFileName), Result);
  end;
end;

function TAtlasTestUnitScans.Forget(const AFileName: string): Boolean;
begin
  Result := FScanned.ContainsKey(KeyOf(AFileName));
  if Result then
  begin
    FScanned.Remove(KeyOf(AFileName));
  end;
end;

procedure TAtlasTestUnitScans.Clear;
begin
  FScanned.Clear;
end;

end.
