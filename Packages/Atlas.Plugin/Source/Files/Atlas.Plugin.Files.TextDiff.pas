/// <summary>Zeilenvergleich zweier Texte für „Vergleichen“ im Sammeldialog.</summary>
/// <remarks>
/// Zeilenvergleich zweier Texte für „Vergleichen“ im Sammeldialog (#536):
/// gleicher Anfang und gleiches Ende fallen weg; bei gleicher Zeilenzahl nur die
/// geänderten Zeilen, sonst der geänderte Block. Zeilen mit Nummer im alten
/// Text, "- " alt, "+ " neu; Blocks nennt die Nummer im neuen Text. Zerlegen (CRLF, LF, CR) und Vergleichen kommen aus
/// Atlas.Text; eine zusätzliche letzte Zeilenschaltung zählt als
/// Unterschied.
/// </remarks>
unit Atlas.Plugin.Files.TextDiff;

interface

uses
  System.SysUtils;

type
  TAtlasTextDiff = class
  public const
    cMaxLines = 400;
    /// <summary>Zeilen Umgebung um einen Block von Blocks.</summary>
    cContext = 3;
  public
    /// <summary>Unterschied von AOld (z. B. Puffer) zu ANew (z. B. Platte); leer, wenn gleich.</summary>
    class function Lines(const AOld, ANew: string): TArray<string>; static;
    /// <summary>Wie Lines, aber jeder geänderte Block für sich mit cContext Zeilen Umgebung und ohne Begrenzung: für
    /// ganze Dateien, deren Änderungen weit auseinanderliegen.</summary>
    class function Blocks(const AOld, ANew: string): TArray<string>; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  Atlas.Text.Lines,
  Atlas.Text.Diff,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  TTextDiffText = (Line, FromLine);

const
  cTexts: array[TAtlasLanguage, TTextDiffText] of string = (
    ('Zeile %d:', 'ab Zeile %d:'),
    ('Line %d:', 'from line %d:'));

{$SCOPEDENUMS OFF}

{ TAtlasTextDiff }

class function TAtlasTextDiff.Lines(const AOld, ANew: string): TArray<string>;
var
  mLabels: TTextDiffLabels;
begin
  mLabels.Line := cTexts[TAtlasTextLanguage.Current, TTextDiffText.Line];
  mLabels.FromLine := cTexts[TAtlasTextLanguage.Current, TTextDiffText.FromLine];
  Result := TTextDiff.ChangedLines(TTextLines.SplitLines(AOld), TTextLines.SplitLines(ANew), mLabels, cMaxLines);
end;

/// <summary>Hängt ALines[AFrom..ATo - 1] mit dem Kennzeichen AMark an ATarget an.</summary>
procedure AppendMarked(ATarget: TList<string>; const AMark: string; const ALines: TArray<string>;
  AFrom, ATo: Integer);
var
  mIndex: Integer;
begin
  for mIndex := AFrom to ATo - 1 do
  begin
    ATarget.Add(AMark + ALines[mIndex]);
  end;
end;

class function TAtlasTextDiff.Blocks(const AOld, ANew: string): TArray<string>;
var
  mOld, mNew: TArray<string>;
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
  mLines: TList<string>;
  mIndex, mDone, mFrom, mEnd, mNext: Integer;
begin
  mOld := TTextLines.SplitLines(AOld);
  mNew := TTextLines.SplitLines(ANew);
  mHunks := TTextDiff.Hunks(mOld, mNew);
  mDone := 0;
  mLines := TList<string>.Create;
  try
    for mIndex := 0 to High(mHunks) do
    begin
      mHunk := mHunks[mIndex];
      mFrom := Max(mDone, mHunk.NewStart - cContext);
      if (mIndex = 0) or (mFrom > mDone) then
      begin
        mLines.Add(Format(cTexts[TAtlasTextLanguage.Current, TTextDiffText.FromLine], [mFrom + 1]));
      end;
      AppendMarked(mLines, '  ', mNew, mFrom, mHunk.NewStart);
      AppendMarked(mLines, '- ', mOld, mHunk.OldStart, mHunk.OldStart + mHunk.OldCount);
      mEnd := mHunk.NewStart + mHunk.NewCount;
      AppendMarked(mLines, '+ ', mNew, mHunk.NewStart, mEnd);
      mNext := Length(mNew);
      if mIndex < High(mHunks) then
      begin
        mNext := mHunks[mIndex + 1].NewStart;
      end;
      mDone := Min(mEnd + cContext, mNext);
      AppendMarked(mLines, '  ', mNew, mEnd, mDone);
    end;
    Result := mLines.ToArray;
  finally
    mLines.Free;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Files.TextDiff', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
