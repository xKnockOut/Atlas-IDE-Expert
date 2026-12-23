/// <summary>Bereich, Änderungen und Meldung zu einem Merge-Konfliktblock.</summary>
/// <remarks>
/// Konfliktblöcke (#1892) in der Sprache des Servers: Atlas.Text.ConflictMarkers erkennt sie im Text (gemeinsam mit dem
/// Plugin), diese Unit liefert dazu den Bereich eines Befunds, die Änderungen zum Auflösen und die Meldung.</remarks>
unit Atlas.Common.Documents.ConflictRanges;

interface

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Konfliktblock als Bereich, Änderungen und Meldung.</summary>
  TConflictRanges = class
  public
    /// <summary>Bereich von ABlock: Anfang der ersten bis Ende der letzten Marke samt Bezeichnung.</summary>
    class function RangeOf(const ABlock: TConflictBlock): TTextRange; static;
    /// <summary>Änderungen, die ABlock nach AChoice auflösen: nur ganze Zeilen löschen
    /// (TConflictMarkers.LinesToRemove). Endet der Text mit der letzten Marke ohne Umbruch, enden sie mit ihr:
    /// ALineCount ist die Zahl der Zeilen, eine Position dahinter lehnt der Editor ab.</summary>
    class function EditsFor(const ABlock: TConflictBlock; AChoice: TConflictChoice;
      ALineCount: Integer): TArray<TTextEdit>; static;
    /// <summary>Meldung zu ABlock mit beiden Bezeichnungen („Ungelöster Merge-Konflikt: "HEAD" gegen "x"“).</summary>
    class function Describe(const ABlock: TConflictBlock): string; static;
  end;

implementation

uses
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Meldung zu einem Konfliktblock in beiden Sprachen.</summary>
  TConflictText = (Unresolved, OwnVersion, OtherVersion, Quoted);

const
  /// <summary>Texte der Meldung je Teil.</summary>
  cTexts: array[TConflictText] of TAtlasText = (
    (De: 'Ungelöster Merge-Konflikt: %s gegen %s'; En: 'Unresolved merge conflict: %s versus %s'),
    (De: 'eigene Fassung'; En: 'own version'),
    (De: 'andere Fassung'; En: 'other version'),
    (De: '"%s"'; En: '"%s"'));

/// <summary>ALabel in Anführungszeichen; ohne Bezeichnung der Text AFallback.</summary>
function SideName(const ALabel: string; AFallback: TConflictText): string;
begin
  Result := cTexts[AFallback].Text;
  if ALabel <> '' then
  begin
    Result := cTexts[TConflictText.Quoted].Fmt([ALabel]);
  end;
end;

{ TConflictRanges }

class function TConflictRanges.RangeOf(const ABlock: TConflictBlock): TTextRange;
begin
  Result := TTextRange.Create(ABlock.StartLine, 0, ABlock.EndLine, TConflictMarkers.EndLength(ABlock));
end;

class function TConflictRanges.EditsFor(const ABlock: TConflictBlock; AChoice: TConflictChoice;
  ALineCount: Integer): TArray<TTextEdit>;
var
  mLines: TArray<TConflictLines>;
  mIndex: Integer;
begin
  mLines := TConflictMarkers.LinesToRemove(ABlock, AChoice);
  Result := nil;
  SetLength(Result, Length(mLines));
  for mIndex := 0 to High(mLines) do
  begin
    Result[mIndex] := TTextEdit.Create(TTextRange.Create(mLines[mIndex].First, 0, mLines[mIndex].Next, 0), '');
    if mLines[mIndex].Next >= ALineCount then
    begin
      Result[mIndex].Range.EndPos := RangeOf(ABlock).EndPos;
    end;
  end;
end;

class function TConflictRanges.Describe(const ABlock: TConflictBlock): string;
begin
  Result := cTexts[TConflictText.Unresolved].Fmt([SideName(ABlock.MineLabel, TConflictText.OwnVersion),
    SideName(ABlock.TheirsLabel, TConflictText.OtherVersion)]);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Documents.ConflictRanges', cTexts);

end.
