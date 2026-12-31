/// <summary>Routinen und Abschnitte einer Datei mit ihren Zeilen, Teil des Baseline-Schlüssels (#97).</summary>
/// <remarks>
/// Reine Werte ohne Verweis auf den Syntaxbaum; Atlas.Common.Findings.Scopes liest sie aus einem Baum oder Text. Zeilen
/// beginnen bei 0 wie im LSP.</remarks>
unit Atlas.Common.Findings.Contract.Scopes;

interface

type
  /// <summary>Benannter Zeilenbereich (Routine oder Abschnitt).</summary>
  TFindingScope = record
    Name: string;
    FirstLine: Integer;
    LastLine: Integer;
  end;

  /// <summary>Routinen und Abschnitte einer Datei; unveränderlich, ohne Verweis auf den Syntaxbaum.</summary>
  TFindingScopes = record
  private
    /// <summary>In Baumreihenfolge: äußere vor inneren Routinen.</summary>
    FRoutines: TArray<TFindingScope>;
    /// <summary>Datei zuerst, dann die Abschnitte.</summary>
    FSections: TArray<TFindingScope>;
  public
    /// <summary>Name der Routine bzw. des Abschnitts an Zeile ALine; '' ohne Bereich.</summary>
    function At(ALine: Integer): string;
    /// <summary>True, wenn die Datei eine Routine mit Rumpf namens AName enthält (ohne Groß- und Kleinschreibung).
    /// </summary>
    function HasRoutine(const AName: string): Boolean;
    /// <summary>Erste Zeile (Kopf) der innersten Routine an ALine; -1 außerhalb einer Routine.</summary>
    function HeaderLine(ALine: Integer): Integer;
    /// <summary>Anzahl der Routinen mit Rumpf.</summary>
    function RoutineCount: Integer;
    /// <summary>Routinen in Baumreihenfolge (Befund-Cache, #3957).</summary>
    function Routines: TArray<TFindingScope>;
    /// <summary>Datei und Abschnitte (Befund-Cache, #3957).</summary>
    function Sections: TArray<TFindingScope>;
    /// <summary>Bereiche aus gespeicherten Routinen und Abschnitten, wie Routines und Sections sie liefern.</summary>
    class function Make(const ARoutines, ASections: TArray<TFindingScope>): TFindingScopes; static;
  end;

implementation

uses
  System.SysUtils;

{ TFindingScopes }

function TFindingScopes.At(ALine: Integer): string;
var
  mIndex: Integer;
begin
  // Die letzte passende Routine ist die innerste: innere stehen hinter ihrer äußeren.
  for mIndex := High(FRoutines) downto 0 do
  begin
    if (FRoutines[mIndex].FirstLine <= ALine) and (ALine <= FRoutines[mIndex].LastLine) then
    begin
      Exit(FRoutines[mIndex].Name);
    end;
  end;
  for mIndex := High(FSections) downto 0 do
  begin
    if (FSections[mIndex].FirstLine <= ALine) and (ALine <= FSections[mIndex].LastLine) then
    begin
      Exit(FSections[mIndex].Name);
    end;
  end;
  // Hinter dem Ende des Baums (z. B. Text nach "end."): die Datei.
  if Length(FSections) > 0 then
  begin
    Result := FSections[0].Name;
  end
  else
  begin
    Result := '';
  end;
end;

function TFindingScopes.HasRoutine(const AName: string): Boolean;
var
  mItem: TFindingScope;
begin
  for mItem in FRoutines do
  begin
    if SameText(mItem.Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TFindingScopes.HeaderLine(ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := High(FRoutines) downto 0 do
  begin
    if (FRoutines[mIndex].FirstLine <= ALine) and (ALine <= FRoutines[mIndex].LastLine) then
    begin
      Exit(FRoutines[mIndex].FirstLine);
    end;
  end;
  Result := -1;
end;

function TFindingScopes.RoutineCount: Integer;
begin
  Result := Length(FRoutines);
end;

function TFindingScopes.Routines: TArray<TFindingScope>;
begin
  Result := FRoutines;
end;

function TFindingScopes.Sections: TArray<TFindingScope>;
begin
  Result := FSections;
end;

class function TFindingScopes.Make(const ARoutines, ASections: TArray<TFindingScope>): TFindingScopes;
begin
  Result.FRoutines := ARoutines;
  Result.FSections := ASections;
end;

end.
