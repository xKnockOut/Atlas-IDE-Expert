/// <summary>Ergebnis des letzten Vergleichs der Änderungsmarken und der Text, zu dem es gehört.</summary>
/// <remarks>
/// Letzter Vergleich zwischen dem Stand in der Vergleichsbasis und dem Puffer (#507), dazu je Änderung, ob sie schon im
/// Staging-Bereich steht (#898). Ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Compared;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Letzter Vergleich; leer (Default), solange keiner fertig ist.</summary>
  TAtlasComparedLines = record
  public
    /// <summary>Verglichener Text des Puffers.</summary>
    Text: string;
    /// <summary>Neu vergleichen, obwohl der Text gleich ist: Der Stand im Repository oder blame ist neu.</summary>
    Stale: Boolean;
    /// <summary>Ein Vergleich läuft im Hintergrund.</summary>
    Busy: Boolean;
    /// <summary>Zeilen im Stand des Repositorys.</summary>
    Old: TArray<string>;
    /// <summary>Zeilen des Puffers.</summary>
    Lines: TArray<string>;
    /// <summary>Zeilenende des Puffers.</summary>
    LineBreak: string;
    /// <summary>Änderungen von Old nach Lines.</summary>
    Changes: TAtlasLineChangeList;
    /// <summary>Je Änderung: Steht sie schon im Staging-Bereich? Leer ohne Staging-Bereich.</summary>
    Staged: TArray<Boolean>;
    /// <summary>Der Editor zeigt Marken aus einem Vergleich.</summary>
    Shown: Boolean;
    /// <summary>Während der Vergleich lief, kam ein neuer Stand: Sein Ergebnis ist gleich wieder veraltet.</summary>
    Overtaken: Boolean;
    /// <summary>Vergleicht den Puffer AText mit dem Stand AOld und, mit AHasIndex, mit dem Staging-Bereich AIndex. Für
    /// den Hintergrund.</summary>
    class function Compute(const AText: string; const AOld, AIndex: TArray<string>;
      AHasIndex: Boolean): TAtlasComparedLines; static;
    /// <summary>Der Stand im Repository oder blame ist neu: Vergleich beim nächsten Takt wiederholen.</summary>
    procedure Expire;
    /// <summary>Übernimmt das Ergebnis ANew des laufenden Vergleichs.</summary>
    procedure Take(const ANew: TAtlasComparedLines);
    /// <summary>Verglichener Text; '', wenn der Vergleich neu laufen muss.</summary>
    function UsableText: string;
    /// <summary>Läuft der Vergleich zum selben Text ABuffer neu? Bis er fertig ist, stehen die Blöcke noch
    /// dort.</summary>
    function Pending(const ABuffer: string): Boolean;
    /// <summary>Steht die Änderung AChange schon ganz im Staging-Bereich?</summary>
    function InIndex(AChange: Integer): Boolean;
    /// <summary>Lässt sich die Änderung AChange stagen: Es gibt einen Staging-Bereich, und sie steht noch nicht darin?
    /// </summary>
    function Stageable(AChange: Integer): Boolean;
    /// <summary>Gehört „Block stagen“ in Menü und Befehlspalette? Nur mit Änderungsmarken (AMarks), eingeschalteter
    /// Funktion (ASetting) und unter Git; SVN kennt keinen Staging-Bereich.</summary>
    class function StageOffered(AMarks, ASetting: Boolean; AKind: TAtlasVcsKind): Boolean; static;
    /// <summary>Beide Stände und ihre Änderungen.</summary>
    function Diff: TAtlasLineDiff;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Editor.LineChanges.Staging;

{ TAtlasComparedLines }

class function TAtlasComparedLines.Compute(const AText: string; const AOld, AIndex: TArray<string>;
  AHasIndex: Boolean): TAtlasComparedLines;
begin
  Result := Default(TAtlasComparedLines);
  Result.Text := AText;
  Result.Old := AOld;
  Result.Lines := TTextLines.SplitLines(AText, Result.LineBreak);
  if Result.LineBreak = '' then
  begin
    Result.LineBreak := sLineBreak;
  end;
  Result.Changes := TAtlasLineChanges.Compute(AOld, Result.Lines);
  if AHasIndex then
  begin
    Result.Staged := TAtlasHunkStaging.StagedFlags(Result.Diff, AIndex);
  end;
  Result.Shown := True;
end;

procedure TAtlasComparedLines.Expire;
begin
  Stale := True;
  Overtaken := Busy;
end;

procedure TAtlasComparedLines.Take(const ANew: TAtlasComparedLines);
var
  mStale: Boolean;
begin
  mStale := Overtaken;
  Self := ANew;
  Stale := mStale;
end;

function TAtlasComparedLines.UsableText: string;
begin
  Result := '';
  if not Stale then
  begin
    Result := Text;
  end;
end;

function TAtlasComparedLines.Pending(const ABuffer: string): Boolean;
begin
  Result := Stale and (Text = ABuffer);
end;

function TAtlasComparedLines.InIndex(AChange: Integer): Boolean;
begin
  Result := (AChange >= 0) and (AChange <= High(Staged)) and Staged[AChange];
end;

function TAtlasComparedLines.Stageable(AChange: Integer): Boolean;
begin
  Result := (AChange >= 0) and (AChange <= High(Staged)) and not Staged[AChange];
end;

class function TAtlasComparedLines.StageOffered(AMarks, ASetting: Boolean; AKind: TAtlasVcsKind): Boolean;
begin
  Result := AMarks and ASetting and (AKind = TAtlasVcsKind.Git);
end;

function TAtlasComparedLines.Diff: TAtlasLineDiff;
begin
  Result.Old := Old;
  Result.New := Lines;
  Result.Changes := Changes;
  Result.LineBreak := LineBreak;
end;

end.
