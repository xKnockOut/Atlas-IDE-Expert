/// <summary>Vergleicht den Puffer mit dem Stand der Vergleichsbasis und mit dem Staging-Bereich.</summary>
/// <remarks>
/// Rechnet das Ergebnis TAtlasComparedLines (#507) und je Änderung, ob sie schon im Staging-Bereich steht (#898). Für
/// den Hintergrund; ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Compared;

interface

uses
  Atlas.IDE.VersionControl.LineChanges.Contract.Compared;

type
  /// <summary>Vergleich der Änderungsmarken.</summary>
  TAtlasLineComparer = class
  public
    /// <summary>Vergleicht den Puffer AText mit dem Stand AOld und, mit AHasIndex, mit dem Staging-Bereich AIndex.
    /// </summary>
    class function Compute(const AText: string; const AOld, AIndex: TArray<string>;
      AHasIndex: Boolean): TAtlasComparedLines; static;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Internals.Staging;

{ TAtlasLineComparer }

class function TAtlasLineComparer.Compute(const AText: string; const AOld, AIndex: TArray<string>;
  AHasIndex: Boolean): TAtlasComparedLines;
begin
  Result := Default(TAtlasComparedLines);
  Result.Text := AText;
  Result.Old := AOld;
  Result.Lines := TTextLines.SplitForInsert(AText, Result.LineBreak);
  Result.Changes := TAtlasLineChanges.Compute(AOld, Result.Lines);
  if AHasIndex then
  begin
    Result.Staged := TAtlasHunkStaging.StagedFlags(Result.Diff, AIndex);
  end;
  Result.Shown := True;
end;

end.
