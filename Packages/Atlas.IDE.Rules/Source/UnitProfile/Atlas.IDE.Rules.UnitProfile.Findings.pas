/// <summary>Abschnitt „Befunde“ des Reiters „Atlas“ ohne VCL und OTA: Befunde einer Unit als Block.</summary>
/// <remarks>
/// Abschnitt „Befunde“ des Reiters „Atlas“ (#2654), ohne VCL und OTA: macht aus den Befunden einer Unit (Atlas, dcc,
/// Error Insight) einen Block. Je Befund eine Zeile „Regel: Meldung“ (erste Zeile der Meldung), daneben die Zeile
/// (1-basiert); Doppelklick springt an den Anfang des Befunds. Das Zeichen folgt der Schwere, sortiert wird im Reiter.
/// Ohne Server ein Hinweis statt Liste; ohne Befunde „Keine Befunde“. Knopf: Fenster „Atlas-Prüfung“.</remarks>
unit Atlas.IDE.Rules.UnitProfile.Findings;

interface

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  TAtlasRulesUnitFindings = record
  public const
    cSectionId = 'findings';
    /// <summary>Vorgabe-Reihenfolge im Reiter: gleich nach dem Kopf.</summary>
    cOrder = 10;
  public
    /// <summary>Block zu AProblems; AAvailable: Läuft der Server mit Problemspeicher?</summary>
    class function Block(const AProblems: TArray<TAtlasProblem>; AAvailable: Boolean): TAtlasUnitProfileBlock;
      static;
    /// <summary>Zeichen zur Schwere.</summary>
    class function MarkOf(ASeverity: TAtlasProblemSeverity): TAtlasUnitProfileMark; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TFindingsText = (Title, NoFindings, NoServer, Line, ShowWindow);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TFindingsText] of string = (
    ('Befunde (%d)',
     'Keine Befunde.',
     'Der Atlas-Server läuft nicht; Befunde gibt es erst mit ihm.',
     'Z. %d',
     'Fenster „Atlas-Prüfung“'),
    ('Findings (%d)',
     'No findings.',
     'The Atlas server is not running; findings need it.',
     'L %d',
     '“Atlas Findings” window'));

function Text(AId: TFindingsText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

/// <summary>Erste Zeile von AText.</summary>
function FirstLine(const AText: string): string;
var
  mEnd: Integer;
begin
  Result := AText;
  mEnd := Pos(#10, Result);
  if mEnd > 0 then
  begin
    Result := Copy(Result, 1, mEnd - 1);
  end;
  Result := TrimRight(Result);
end;

{ TAtlasRulesUnitFindings }

class function TAtlasRulesUnitFindings.MarkOf(ASeverity: TAtlasProblemSeverity): TAtlasUnitProfileMark;
begin
  case ASeverity of
    TAtlasProblemSeverity.Error:
      Result := TAtlasUnitProfileMark.Error;
    TAtlasProblemSeverity.Warning:
      Result := TAtlasUnitProfileMark.Warning;
    TAtlasProblemSeverity.Hint:
      Result := TAtlasUnitProfileMark.Hint;
  else
    Result := TAtlasUnitProfileMark.Info;
  end;
end;

class function TAtlasRulesUnitFindings.Block(const AProblems: TArray<TAtlasProblem>;
  AAvailable: Boolean): TAtlasUnitProfileBlock;
var
  mIndex: Integer;
  mProblem: TAtlasProblem;
  mText: string;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := Format(Text(TFindingsText.Title), [Length(AProblems)]);
  Result.ActionCaption := Text(TFindingsText.ShowWindow);
  if not AAvailable then
  begin
    Result.Summary := Text(TFindingsText.NoServer);
    Exit;
  end;
  if AProblems = nil then
  begin
    Result.Summary := Text(TFindingsText.NoFindings);
    Exit;
  end;
  SetLength(Result.Items, Length(AProblems));
  for mIndex := 0 to High(AProblems) do
  begin
    mProblem := AProblems[mIndex];
    mText := FirstLine(mProblem.Message);
    if mProblem.Code <> '' then
    begin
      mText := mProblem.Code + ': ' + mText;
    end;
    Result.Items[mIndex] := TAtlasUnitProfileItem.Create(mText,
      Format(Text(TFindingsText.Line), [mProblem.StartLine + 1]), MarkOf(mProblem.Severity), '',
      mProblem.StartLine, mProblem.StartCharacter);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Rules.UnitProfile.Findings', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
