/// <summary>Folgt dem Vergleich der gezeigten Datei im Takt der Gliederung.</summary>
/// <remarks>
/// Eine Meldung über einen neuen Vergleich gibt es nicht (#2576): TAtlasOutlineChangeFollower fragt ihn im Takt der
/// Gliederung und sagt, wann er sich geändert hat.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.ChangeFollower;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Contract.Changes;

type
  /// <summary>Letzter Vergleichsstand der gezeigten Datei; leer (Default) ohne.</summary>
  TAtlasOutlineChangeFollower = record
  private
    FFileName: string;
    FKnown: Boolean;
    /// <summary>Änderungen, wie zuletzt geliefert; nur zum Vergleich mit dem nächsten Takt.</summary>
    FDelivered: TAtlasLineChangeList;
    /// <summary>Text, an dem FChanges ausgerichtet ist.</summary>
    FText: string;
    FChanges: TAtlasLineChangeList;
    /// <summary>Im letzten Takt fehlten die Änderungen zum ersten Mal.</summary>
    FGone: Boolean;
    /// <summary>Vergisst den Stand; True, wenn es einen gab.</summary>
    function Forget: Boolean;
    /// <summary>Übernimmt AKnown und die gelieferten Änderungen ADelivered für den Text AText mit den Zeilen
    /// ALines, ausgerichtet von APlan.</summary>
    procedure Take(const APlan: IAtlasOutlineChangePlan; AKnown: Boolean; const ADelivered: TAtlasLineChangeList;
      const AText: string; const ALines: TArray<string>);
  public
    /// <summary>Ein Takt: fragt ASource nach dem Vergleich zu AFileName; AText ist der Text, zu dem die Knoten gehören.
    /// True, wenn sich der Stand geändert hat. Ohne ASource (Marken aus) und bei einer anderen Datei verfällt der
    /// alte sofort. Leere und fehlende Änderungen gelten erst beim zweiten Takt in Folge, weil der Vergleich beim
    /// Laden der Vergleichsbasis kurz leer ist; Änderungen zu einem Text mit anderer Zeilenzahl warten. Ein neuer
    /// Text richtet auch dieselben Änderungen neu aus: Der Vergleich ist oft vor den Knoten fertig.</summary>
    function Follow(const APlan: IAtlasOutlineChangePlan; const ASource: IAtlasLineChangesLookup;
      const AFileName, AText: string): Boolean;
    /// <summary>Gibt es einen Vergleich, auch ohne Unterschied?</summary>
    property Known: Boolean read FKnown;
    /// <summary>Änderungen für IAtlasOutlineChangePlan.Build (Aligned).</summary>
    property Changes: TAtlasLineChangeList read FChanges;
  end;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Text.PathKeys;

{ TAtlasOutlineChangeFollower }

/// <summary>Sind es dieselben Zeilen?</summary>
function SameLines(const ALeft, ARight: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft)) do
  begin
    Result := ALeft[mIndex] = ARight[mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Nennen beide Listen dieselben Blöcke?</summary>
function SameChanges(const ALeft, ARight: TAtlasLineChangeList): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  mIndex := 0;
  while Result and (mIndex <= High(ALeft)) do
  begin
    Result := (ALeft[mIndex].Kind = ARight[mIndex].Kind) and (ALeft[mIndex].Line = ARight[mIndex].Line) and
      (ALeft[mIndex].Count = ARight[mIndex].Count) and (ALeft[mIndex].OldLine = ARight[mIndex].OldLine) and
      SameLines(ALeft[mIndex].OldLines, ARight[mIndex].OldLines);
    Inc(mIndex);
  end;
end;

/// <summary>Vergleich von ASource zu AFileName; False ohne angemeldete Marken oder ohne Vergleich, AChanges ist dann
/// leer.</summary>
function Ask(const ASource: IAtlasLineChangesLookup; const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
var
  mMarks: IAtlasLineChanges;
begin
  AChanges := nil;
  ALineCount := 0;
  mMarks := ASource.Current;
  Result := (mMarks <> nil) and mMarks.Snapshot(AFileName, AChanges, ALineCount);
  if not Result then
  begin
    AChanges := nil;
  end;
end;

function TAtlasOutlineChangeFollower.Forget: Boolean;
begin
  Result := FKnown;
  Self := Default(TAtlasOutlineChangeFollower);
end;

procedure TAtlasOutlineChangeFollower.Take(const APlan: IAtlasOutlineChangePlan; AKnown: Boolean;
  const ADelivered: TAtlasLineChangeList; const AText: string; const ALines: TArray<string>);
begin
  FKnown := AKnown;
  FDelivered := ADelivered;
  FText := AText;
  FChanges := APlan.Aligned(ADelivered, ALines);
end;

function TAtlasOutlineChangeFollower.Follow(const APlan: IAtlasOutlineChangePlan;
  const ASource: IAtlasLineChangesLookup; const AFileName, AText: string): Boolean;
var
  mChanges: TAtlasLineChangeList;
  mLines: TArray<string>;
  mCount: Integer;
  mKnown, mGone, mReady: Boolean;
begin
  Result := False;
  if (ASource = nil) or not TPathKeys.Same(AFileName, FFileName) then
  begin
    Result := Forget;
    FFileName := AFileName;
  end;
  if ASource = nil then
  begin
    Exit;
  end;
  mKnown := Ask(ASource, AFileName, mChanges, mCount);
  mGone := FGone;
  FGone := False;
  if (mKnown = FKnown) and SameChanges(mChanges, FDelivered) and ((mChanges = nil) or (AText = FText)) then
  begin
    Exit;
  end;
  mLines := nil;
  if mChanges = nil then
  begin
    FGone := not mGone;
    mReady := mGone;
  end
  else
  begin
    mLines := TTextLines.SplitLines(AText);
    mReady := Length(mLines) = mCount;
  end;
  if mReady then
  begin
    Take(APlan, mKnown, mChanges, AText, mLines);
    Result := True;
  end;
end;

end.
