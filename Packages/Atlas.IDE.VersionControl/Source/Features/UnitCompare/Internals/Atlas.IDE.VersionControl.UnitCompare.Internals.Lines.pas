/// <summary>Zeilenvergleich zweier Stände einer Unit für den Atlas-Vergleich (#2055): ganze Unit um ihre Änderungen
/// herum oder nur ausgewählte Zeilenblöcke, mit den Nummern beider Seiten.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Internals.Lines;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.VersionControl.UnitCompare.Contract;

type
  /// <summary>Vergleicht Zeilen von AOldText mit ANewText und sammelt sie; nacheinander für mehrere Ausschnitte.
  /// </summary>
  TAtlasCompareLines = class
  private type
    /// <summary>Ausschnitt eines Standes: Zeilen und ihre Nummern ab 1.</summary>
    TSide = record
      Texts: TArray<string>;
      Numbers: TArray<Integer>;
      /// <summary>Ausschnitt ASpans von ALines.</summary>
      class function From(const ALines: TArray<string>; const ASpans: TArray<TAtlasCompareSpan>): TSide; static;
    end;
  public const
    /// <summary>So viele gleiche Zeilen stehen bei der ganzen Unit um eine Änderung herum.</summary>
    cContext = 3;
  private
    FOld: TArray<string>;
    FNew: TArray<string>;
    FLines: TList<TAtlasCompareLine>;
    /// <summary>Zuletzt gesammelte Nummer je Seite; 0 am Anfang eines Ausschnitts.</summary>
    FLastOld: Integer;
    FLastNew: Integer;
    /// <summary>Zeile AText der Art AKind mit den Nummern AOldNumber und ANewNumber (0 ohne); fehlen davor Zeilen,
    /// zuerst eine Lücke.</summary>
    procedure Add(AKind: TAtlasCompareLineKind; AOldNumber, ANewNumber: Integer; const AText: string);
    /// <summary>Lücke, wenn schon Zeilen da sind und die letzte keine ist.</summary>
    procedure AddGap;
    /// <summary>Beide Ausschnitte vergleichen; AContext gleiche Zeilen um eine Änderung, -1 = alle.</summary>
    procedure Compare(const AOld, ANew: TSide; AContext: Integer);
  public
    /// <summary>Zeilenvergleich von AOldText mit ANewText, noch ohne Ausschnitt.</summary>
    constructor Create(const AOldText, ANewText: string);
    destructor Destroy; override;
    /// <summary>Nimmt die Zeilen AOldSpans und ANewSpans auf. Bei gleich vielen Blöcken wird jeder mit seinem
    /// Gegenstück verglichen, sonst alle zusammen.</summary>
    procedure AddSpans(const AOldSpans, ANewSpans: TArray<TAtlasCompareSpan>);
    /// <summary>Nimmt beide Texte ganz auf, gleiche Zeilen nur um Änderungen herum.</summary>
    procedure AddAll;
    /// <summary>Gesammelte Zeilen.</summary>
    function ToArray: TArray<TAtlasCompareLine>;
    /// <summary>Zählt neue und entfallene Zeilen von AOldText nach ANewText.</summary>
    class procedure Count(const AOldText, ANewText: string; out AAdded, ARemoved: Integer); static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Diff,
  Atlas.Text.Lines;

/// <summary>Zeilen von AText; keine, wenn er leer ist.</summary>
function LinesOf(const AText: string): TArray<string>;
begin
  Result := nil;
  if AText <> '' then
  begin
    Result := TTextLines.SplitLines(AText);
  end;
end;

/// <summary>Alle Zeilen ALines als ein Block.</summary>
function WholeSpan(const ALines: TArray<string>): TArray<TAtlasCompareSpan>;
begin
  Result := nil;
  if ALines <> nil then
  begin
    SetLength(Result, 1);
    Result[0].First := 1;
    Result[0].Last := Length(ALines);
  end;
end;

{ TAtlasCompareLines.TSide }

class function TAtlasCompareLines.TSide.From(const ALines: TArray<string>;
  const ASpans: TArray<TAtlasCompareSpan>): TSide;
var
  mSpan: TAtlasCompareSpan;
  mLine, mCount: Integer;
begin
  mCount := 0;
  for mSpan in ASpans do
  begin
    Inc(mCount, Max(0, Min(mSpan.Last, Length(ALines)) - Max(1, mSpan.First) + 1));
  end;
  Result := Default(TSide);
  SetLength(Result.Texts, mCount);
  SetLength(Result.Numbers, mCount);
  mCount := 0;
  for mSpan in ASpans do
  begin
    for mLine := Max(1, mSpan.First) to Min(mSpan.Last, Length(ALines)) do
    begin
      Result.Texts[mCount] := ALines[mLine - 1];
      Result.Numbers[mCount] := mLine;
      Inc(mCount);
    end;
  end;
end;

{ TAtlasCompareLines }

constructor TAtlasCompareLines.Create(const AOldText, ANewText: string);
begin
  inherited Create;
  FOld := LinesOf(AOldText);
  FNew := LinesOf(ANewText);
  FLines := TList<TAtlasCompareLine>.Create;
end;

destructor TAtlasCompareLines.Destroy;
begin
  FreeAndNil(FLines);
  inherited Destroy;
end;

procedure TAtlasCompareLines.AddGap;
var
  mGap: TAtlasCompareLine;
begin
  if (FLines.Count > 0) and (FLines.Last.Kind <> TAtlasCompareLineKind.Gap) then
  begin
    mGap := Default(TAtlasCompareLine);
    mGap.Kind := TAtlasCompareLineKind.Gap;
    FLines.Add(mGap);
  end;
end;

procedure TAtlasCompareLines.Add(AKind: TAtlasCompareLineKind; AOldNumber, ANewNumber: Integer;
  const AText: string);
var
  mLine: TAtlasCompareLine;
begin
  if ((FLastOld > 0) and (AOldNumber > FLastOld + 1)) or ((FLastNew > 0) and (ANewNumber > FLastNew + 1)) then
  begin
    AddGap;
  end;
  mLine.Kind := AKind;
  mLine.OldNumber := AOldNumber;
  mLine.NewNumber := ANewNumber;
  mLine.Text := AText;
  FLines.Add(mLine);
  FLastOld := Max(FLastOld, AOldNumber);
  FLastNew := Max(FLastNew, ANewNumber);
end;

procedure TAtlasCompareLines.Compare(const AOld, ANew: TSide; AContext: Integer);
var
  mHunk: TTextLineHunk;
  mOld, mNew: Integer;

  /// <summary>Gleiche Zeilen bis vor ANewEnd; ohne Umgebung am Rand, an dem keine Änderung liegt.</summary>
  procedure AddSame(ANewEnd: Integer; AAfterHunk, ABeforeHunk: Boolean);
  var
    mHead, mTail: Integer;
  begin
    mHead := mNew + IfThen(AAfterHunk, AContext, 0);
    mTail := ANewEnd - IfThen(ABeforeHunk, AContext, 0);
    while mNew < ANewEnd do
    begin
      if (AContext < 0) or (mNew < mHead) or (mNew >= mTail) then
      begin
        Add(TAtlasCompareLineKind.Same, AOld.Numbers[mOld], ANew.Numbers[mNew], ANew.Texts[mNew]);
      end;
      Inc(mOld);
      Inc(mNew);
    end;
  end;

begin
  AddGap;
  FLastOld := 0;
  FLastNew := 0;
  mOld := 0;
  mNew := 0;
  for mHunk in TTextDiff.Hunks(AOld.Texts, ANew.Texts) do
  begin
    AddSame(mHunk.NewStart, mOld + mNew > 0, True);
    for mOld := mHunk.OldStart to mHunk.OldStart + mHunk.OldCount - 1 do
    begin
      Add(TAtlasCompareLineKind.Removed, AOld.Numbers[mOld], 0, AOld.Texts[mOld]);
    end;
    for mNew := mHunk.NewStart to mHunk.NewStart + mHunk.NewCount - 1 do
    begin
      Add(TAtlasCompareLineKind.Added, 0, ANew.Numbers[mNew], ANew.Texts[mNew]);
    end;
    mOld := mHunk.OldStart + mHunk.OldCount;
    mNew := mHunk.NewStart + mHunk.NewCount;
  end;
  AddSame(Length(ANew.Texts), mOld + mNew > 0, False);
end;

procedure TAtlasCompareLines.AddSpans(const AOldSpans, ANewSpans: TArray<TAtlasCompareSpan>);
var
  mIndex: Integer;
begin
  if Length(AOldSpans) = Length(ANewSpans) then
  begin
    for mIndex := 0 to High(AOldSpans) do
    begin
      Compare(TSide.From(FOld, [AOldSpans[mIndex]]), TSide.From(FNew, [ANewSpans[mIndex]]), -1);
    end;
  end
  else
  begin
    Compare(TSide.From(FOld, AOldSpans), TSide.From(FNew, ANewSpans), -1);
  end;
end;

procedure TAtlasCompareLines.AddAll;
begin
  Compare(TSide.From(FOld, WholeSpan(FOld)), TSide.From(FNew, WholeSpan(FNew)), cContext);
end;

function TAtlasCompareLines.ToArray: TArray<TAtlasCompareLine>;
begin
  Result := FLines.ToArray;
end;

class procedure TAtlasCompareLines.Count(const AOldText, ANewText: string; out AAdded, ARemoved: Integer);
var
  mHunk: TTextLineHunk;
begin
  AAdded := 0;
  ARemoved := 0;
  for mHunk in TTextDiff.Hunks(LinesOf(AOldText), LinesOf(ANewText)) do
  begin
    Inc(AAdded, mHunk.NewCount);
    Inc(ARemoved, mHunk.OldCount);
  end;
end;

end.
