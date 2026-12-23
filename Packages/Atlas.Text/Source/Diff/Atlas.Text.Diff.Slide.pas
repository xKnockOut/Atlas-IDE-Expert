/// <summary>Zeilenvergleich wie TTextDiff.Hunks, eingefügte und entfernte Blöcke wie bei git nach unten geschoben.
/// </summary>
/// <remarks>TTextDiff schneidet das gemeinsame Ende möglichst weit nach oben ab. Eine eingefügte Methode beginnt dann
/// beim „end;“ der Methode davor und endet vor ihrem eigenen. Hier wandert ein Block, der nur einfügt oder nur
/// entfernt, so weit nach unten, wie die Zeilen gleich bleiben: Er beginnt mit dem Kopf der Methode. Die Texte, die
/// sich aus den Blöcken bilden lassen, bleiben dabei gleich.</remarks>
unit Atlas.Text.Diff.Slide;

interface

uses
  Atlas.Text.Diff;

type
  /// <summary>Geänderte Blöcke, nach unten geschoben.</summary>
  TTextDiffSlide = class
  private
    /// <summary>Schiebt den Block ab AStart mit ACount Zeilen von ALines nach unten, solange seine erste Zeile der
    /// Zeile hinter ihm gleicht; AOtherStart (Stelle auf der anderen Seite) wandert mit, ALimit: Anfang des nächsten
    /// Blocks.</summary>
    class procedure SlideDown(var AStart, AOtherStart: Integer; ACount, ALimit: Integer;
      const ALines: TArray<string>); static;
  public
    /// <summary>Geänderte Blöcke von AOld nach ANew, aufsteigend.</summary>
    class function Hunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>; static;
  end;

implementation

{ TTextDiffSlide }

class procedure TTextDiffSlide.SlideDown(var AStart, AOtherStart: Integer; ACount, ALimit: Integer;
  const ALines: TArray<string>);
begin
  while (AStart + ACount < ALimit) and (ALines[AStart] = ALines[AStart + ACount]) do
  begin
    Inc(AStart);
    Inc(AOtherStart);
  end;
end;

class function TTextDiffSlide.Hunks(const AOld, ANew: TArray<string>): TArray<TTextLineHunk>;
var
  mIndex, mOldLimit, mNewLimit: Integer;
begin
  Result := TTextDiff.Hunks(AOld, ANew);
  for mIndex := 0 to High(Result) do
  begin
    mOldLimit := Length(AOld);
    mNewLimit := Length(ANew);
    if mIndex < High(Result) then
    begin
      mOldLimit := Result[mIndex + 1].OldStart;
      mNewLimit := Result[mIndex + 1].NewStart;
    end;
    if (Result[mIndex].OldCount = 0) and (Result[mIndex].NewCount > 0) then
    begin
      SlideDown(Result[mIndex].NewStart, Result[mIndex].OldStart, Result[mIndex].NewCount, mNewLimit, ANew);
    end
    else if (Result[mIndex].NewCount = 0) and (Result[mIndex].OldCount > 0) then
    begin
      SlideDown(Result[mIndex].OldStart, Result[mIndex].NewStart, Result[mIndex].OldCount, mOldLimit, AOld);
    end;
  end;
end;

end.
