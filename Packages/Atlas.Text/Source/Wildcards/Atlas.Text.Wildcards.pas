/// <summary>Vergleich eines Textes mit einem Muster, in dem * für beliebig viele Zeichen steht (auch keins). Gemeinsame
/// Grundlage für alles, was Namen mit einfachen Mustern abgleicht: Schrittfilter (Atlas.Text.StepFilter), Branch-
/// Muster der Prüfung vor dem Compile (Atlas.IDE.BuildPipeline.Pipeline.GateLevels). Kein ? und keine
/// Zeichenklassen: Was ein Muster nicht ausdrücken kann, ist ein anderes Muster.</summary>
unit Atlas.Text.Wildcards;

interface

type
  TTextWildcards = class
  public
    /// <summary>Passt AText auf APattern? * steht für beliebig viele Zeichen, alle anderen Zeichen müssen gleich
    /// sein (mit AIgnoreCase ohne Groß-/Kleinschreibung). Ein leeres Muster passt nur auf einen leeren Text.
    /// </summary>
    class function Match(const APattern, AText: string; AIgnoreCase: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

{ TTextWildcards }

class function TTextWildcards.Match(const APattern, AText: string; AIgnoreCase: Boolean): Boolean;
var
  mPatternText, mText: string;
  mPattern, mIndex, mStar, mMark: Integer;
begin
  mPatternText := APattern;
  mText := AText;
  if AIgnoreCase then
  begin
    mPatternText := LowerCase(mPatternText);
    mText := LowerCase(mText);
  end;
  // Bei einem Fehlschlag springt der Vergleich hinter den letzten * zurück.
  mPattern := 1;
  mIndex := 1;
  mStar := 0;
  mMark := 0;
  while mIndex <= Length(mText) do
  begin
    if (mPattern <= Length(mPatternText)) and (mPatternText[mPattern] = '*') then
    begin
      mStar := mPattern;
      mMark := mIndex;
      Inc(mPattern);
    end
    else if (mPattern <= Length(mPatternText)) and (mPatternText[mPattern] = mText[mIndex]) then
    begin
      Inc(mPattern);
      Inc(mIndex);
    end
    else if mStar > 0 then
    begin
      mPattern := mStar + 1;
      Inc(mMark);
      mIndex := mMark;
    end
    else
    begin
      Exit(False);
    end;
  end;
  while (mPattern <= Length(mPatternText)) and (mPatternText[mPattern] = '*') do
  begin
    Inc(mPattern);
  end;
  Result := mPattern > Length(mPatternText);
end;

end.
