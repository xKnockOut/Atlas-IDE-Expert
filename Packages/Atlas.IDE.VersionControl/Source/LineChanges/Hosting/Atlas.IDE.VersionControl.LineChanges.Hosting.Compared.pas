/// <summary>Ergebnis des letzten Vergleichs der Änderungsmarken und der Text, zu dem es gehört.</summary>
/// <remarks>
/// Letzter Vergleich zwischen dem Stand in der Vergleichsbasis und dem Puffer (#507), dazu je Änderung, ob sie schon im
/// Staging-Bereich steht (#898). Ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Compared;

interface

uses
  Atlas.Plugin.Editor.Contract;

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
    /// <summary>Der Editor hat Marken aus diesem Vergleich gezeichnet.</summary>
    Shown: Boolean;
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
    /// <summary>Beide Stände und ihre Änderungen.</summary>
    function Diff: TAtlasLineDiff;
  end;

implementation

{ TAtlasComparedLines }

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

function TAtlasComparedLines.Diff: TAtlasLineDiff;
begin
  Result.Old := Old;
  Result.New := Lines;
  Result.Changes := Changes;
end;

end.
