/// <summary>Stellen eines Befunds, die das Fenster „Atlas-Prüfung“ als Unterzeilen zeigt: weitere Stellen oder Schritte
/// des Wegs.</summary>
/// <remarks>
/// Stellen eines Befunds, die das Fenster „Atlas-Prüfung“ als Unterzeilen zeigt: die weiteren Stellen (#2569,
/// Problem.Related) oder, bei einem Datenflussbefund mit Weg, dessen nummerierte Schritte (#2574, Problem.Path).
/// Der Weg ersetzt die weiteren Stellen, denn er nennt auch die Freigabe, die dort steht. Ohne VCL und ohne Zustand;
/// ob der Weg gezeigt wird, bestimmt problems.findingPath, das der Aufrufer übergibt.
/// </remarks>
unit Atlas.Plugin.Problems.Places;

interface

uses
  Atlas.Plugin.Problems.Contract;

type
  TAtlasFindingPlaces = class abstract
  public
    const
      /// <summary>Ein Weg mit weniger Schritten zeigt nichts, was die Meldung nicht schon sagt.</summary>
      cMinSteps = 2;
      /// <summary>Höchste Nummer mit eigener Marke (⑳); danach „21.“.</summary>
      cMaxMark = 20;
      /// <summary>Zeichen der Marke ① (U+2460); die weiteren folgen unmittelbar.</summary>
      cFirstMark = $2460;
    /// <summary>Nummernmarke ①, ② … ⑳ des Schritts ANumber (ab 1); darüber „21.“.</summary>
    class function StepMark(ANumber: Integer): string; static;
    /// <summary>Hat der Befund einen Weg, der gezeigt werden soll?</summary>
    class function HasPath(const AFinding: TAtlasFinding; AShowPath: Boolean): Boolean; static;
    /// <summary>Stellen für die Unterzeilen: bei einem Weg seine Schritte (Beschriftung mit Nummernmarke, die
    /// Datei der geprüften Unit, wenn der Schritt keine nennt), sonst die weiteren Stellen.</summary>
    class function ForFinding(const AFinding: TAtlasFinding; AShowPath: Boolean): TArray<TAtlasProblemRelated>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Uris;

class function TAtlasFindingPlaces.StepMark(ANumber: Integer): string;
begin
  if (ANumber >= 1) and (ANumber <= cMaxMark) then
  begin
    Result := Char(cFirstMark + ANumber - 1);
  end
  else
  begin
    Result := IntToStr(ANumber) + '.';
  end;
end;

class function TAtlasFindingPlaces.HasPath(const AFinding: TAtlasFinding; AShowPath: Boolean): Boolean;
begin
  Result := AShowPath and (Length(AFinding.Problem.Path) >= cMinSteps);
end;

class function TAtlasFindingPlaces.ForFinding(const AFinding: TAtlasFinding; AShowPath: Boolean):
  TArray<TAtlasProblemRelated>;
var
  mIndex: Integer;
  mUnitUri: string;
begin
  if not HasPath(AFinding, AShowPath) then
  begin
    Exit(AFinding.Problem.Related);
  end;
  mUnitUri := TLspUris.FromPath(AFinding.FileName);
  SetLength(Result, Length(AFinding.Problem.Path));
  for mIndex := 0 to High(AFinding.Problem.Path) do
  begin
    Result[mIndex].Uri := AFinding.Problem.Path[mIndex].Uri;
    if Result[mIndex].Uri = '' then
    begin
      Result[mIndex].Uri := mUnitUri;
    end;
    Result[mIndex].Line := AFinding.Problem.Path[mIndex].Line;
    Result[mIndex].Character := AFinding.Problem.Path[mIndex].Character;
    Result[mIndex].Message := StepMark(mIndex + 1) + ' ' + AFinding.Problem.Path[mIndex].Message;
  end;
end;

end.
