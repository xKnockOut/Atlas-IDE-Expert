/// <summary>Unterzeilen eines Befunds mit weiteren Stellen ohne VCL: Spalte des Aufklapppfeils und Inhalt der
/// Zellen.</summary>
/// <remarks>
/// Unterzeilen eines Befunds mit weiteren Stellen (#2569) ohne VCL: in welcher Spalte der Aufklapppfeil und die
/// Beschriftung stehen und was die Zellen einer Unterzeile zeigen. Die Liste des Fensters
/// (Atlas.IDE.Base.Platform.Problems.FrameList) zeichnet nur noch, was hier bestimmt wird.
/// </remarks>
unit Atlas.Plugin.Problems.RelatedCells;

interface

uses
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.FindingsView;

type
  TAtlasRelatedCells = class abstract
  public
    const
      /// <summary>Einzug der Beschriftung in Unterzeilen (Leerzeichen).</summary>
      cIndent = '      ';
    /// <summary>Spalte, in der der Aufklapppfeil und die Beschriftung stehen: die Meldung, sonst die erste gezeigte
    /// Spalte nach dem Symbol. AShown sind die gezeigten Spalten mit dem Symbol an erster Stelle.</summary>
    class function Column(const AShown: TArray<TAtlasFindingColumn>): TAtlasFindingColumn; static;
    /// <summary>Spalte Column als Teilelement der Liste (Index in AShown); -1 ohne.</summary>
    class function SubItem(const AShown: TArray<TAtlasFindingColumn>): Integer; static;
    /// <summary>Text der Spalte AColumn in der Unterzeile ARow: die Beschriftung eingerückt in der Spalte
    /// ARelatedColumn, in der Spalte „Stelle“ der Ort.</summary>
    class function Text(AView: TAtlasFindingsView; const ARow: TAtlasFindingRow; AColumn, ARelatedColumn:
      TAtlasFindingColumn): string; static;
  end;

implementation

uses
  Atlas.Plugin.Problems.Places;

class function TAtlasRelatedCells.Column(const AShown: TArray<TAtlasFindingColumn>): TAtlasFindingColumn;
var
  mIndex: Integer;
begin
  Result := TAtlasFindingColumn.Message;
  for mIndex := 1 to High(AShown) do
  begin
    if AShown[mIndex] = TAtlasFindingColumn.Message then
    begin
      Exit;
    end;
  end;
  // Meldung ausgeblendet: die erste gezeigte Spalte nach dem Symbol.
  if Length(AShown) > 1 then
  begin
    Result := AShown[1];
  end;
end;

class function TAtlasRelatedCells.SubItem(const AShown: TArray<TAtlasFindingColumn>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 1 to High(AShown) do
  begin
    if AShown[mIndex] = Column(AShown) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasRelatedCells.Text(AView: TAtlasFindingsView; const ARow: TAtlasFindingRow; AColumn,
  ARelatedColumn: TAtlasFindingColumn): string;
var
  mPlace: TAtlasFinding;
begin
  Result := '';
  if not AView.RelatedPlaceOf(ARow, mPlace) then
  begin
    // Stelle ohne Datei (kein file-URI): nur die Beschriftung, ohne Ort; springen lässt sich dorthin nicht.
    mPlace := AView.Finding(ARow.Finding);
    mPlace.Problem.Message := TAtlasFindingPlaces.ForFinding(mPlace, AView.ShowPath)[ARow.RelatedIndex].Message;
    mPlace.FileName := '';
  end;
  if AColumn = ARelatedColumn then
  begin
    Result := cIndent + mPlace.Problem.Message;
  end
  else if (AColumn = TAtlasFindingColumn.Location) and (mPlace.FileName <> '') then
  begin
    Result := mPlace.Location;
  end;
end;

end.
