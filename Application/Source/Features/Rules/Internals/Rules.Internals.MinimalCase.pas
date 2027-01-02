/// <summary>Bildet den Minimalfall zu einem Fehlalarm (#2604): Stummel, Verkleinern und Neutralisieren, jede Stufe nur,
/// solange die Regel anschlägt.</summary>
/// <remarks>
/// Minimalfall zu einem Fehlalarm (#2604): Stummel, Verkleinern und Neutralisieren hintereinander, jede Stufe nur,
/// solange die Regel im Ergebnis weiter anschlägt (siehe Rules.Internals.MinimalCase.Types). Gelingt eine
/// Stufe nicht, bleibt der letzte Stand, der anschlägt, und die Stufe steht in Kept. Schlägt die Regel schon im
/// Ausgangstext allein nicht an (sie hängt an mehr als dieser Unit), ist FiresStill False.</remarks>
unit Rules.Internals.MinimalCase;

interface

uses
  Rules.Internals.MinimalCase.Types;

type
  TMinimalCase = class
  public
    /// <summary>Minimalfall zu AText. ACheck prüft, ob die Regel in einem Text anschlägt; AStubber (nil = keiner)
    /// setzt Stummel für Units des Projekts ein; AIsLibrary (nil = nur Sprachwörter) sagt, welche Namen beim
    /// Neutralisieren bleiben.</summary>
    class function Build(const AText: string; const ACheck: TMinimalCaseCheck; const AStubber: TMinimalCaseStubber;
      const AIsLibrary: TMinimalCaseIsLibraryName; const AOptions: TMinimalCaseOptions): TMinimalCaseResult; static;
    /// <summary>Zahl der Zeilen von AText (0 für den leeren Text).</summary>
    class function LineCount(const AText: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.MinimalCase.Directives,
  Rules.Internals.MinimalCase.Reducer,
  Rules.Internals.MinimalCase.Neutralizer;

type
  /// <summary>Lauf von Build: Zwischenstand und Zähler.</summary>
  TCaseRun = class
  private
    FCheck: TMinimalCaseCheck;
    FIsLibrary: TMinimalCaseIsLibraryName;
    FResult: TMinimalCaseResult;
    FText: string;
    function Passes(const AText: string): Boolean;
    procedure TryStep(AStep: TMinimalCaseStep; const ACandidate: string);
    procedure ScrubStrings;
    procedure Neutralize;
  public
    constructor Create(const AText: string; const ACheck: TMinimalCaseCheck;
      const AIsLibrary: TMinimalCaseIsLibraryName);
    function Start(const AStubber: TMinimalCaseStubber): Boolean;
    procedure Reduce(const AOptions: TMinimalCaseOptions);
    function Finish: TMinimalCaseResult;
  end;

{ TCaseRun }

constructor TCaseRun.Create(const AText: string; const ACheck: TMinimalCaseCheck;
  const AIsLibrary: TMinimalCaseIsLibraryName);
begin
  inherited Create;
  FCheck := ACheck;
  FIsLibrary := AIsLibrary;
  FText := AText;
  FResult := Default(TMinimalCaseResult);
  FResult.Text := AText;
  FResult.OriginalLines := TMinimalCase.LineCount(AText);
end;

function TCaseRun.Passes(const AText: string): Boolean;
begin
  Inc(FResult.Checks);
  Result := FCheck(AText);
end;

/// <summary>Nimmt ACandidate als neuen Stand, wenn die Regel dort anschlägt; sonst merkt sich die Stufe in Kept.
/// </summary>
procedure TCaseRun.TryStep(AStep: TMinimalCaseStep; const ACandidate: string);
begin
  if ACandidate = FText then
  begin
    Exit;
  end;
  if Passes(ACandidate) then
  begin
    FText := ACandidate;
    Include(FResult.Applied, AStep);
  end
  else
  begin
    Include(FResult.Kept, AStep);
  end;
end;

/// <summary>Ausgangstext, mit Stummeln wenn die Regel auch dann anschlägt; False, wenn sie nirgends anschlägt.
/// </summary>
function TCaseRun.Start(const AStubber: TMinimalCaseStubber): Boolean;
var
  mStubbed: string;
begin
  if Assigned(AStubber) then
  begin
    mStubbed := AStubber(FText);
    if (mStubbed <> FText) and Passes(mStubbed) then
    begin
      FText := mStubbed;
      Include(FResult.Applied, TMinimalCaseStep.Stubs);
    end
    else if mStubbed <> FText then
    begin
      Include(FResult.Kept, TMinimalCaseStep.Stubs);
    end;
  end;
  Result := (TMinimalCaseStep.Stubs in FResult.Applied) or Passes(FText);
  FResult.FiresStill := Result;
end;

procedure TCaseRun.Reduce(const AOptions: TMinimalCaseOptions);
var
  mReduced: string;
  mComplete: Boolean;
begin
  mReduced := TMinimalCaseReducer.Reduce(FText, FCheck, AOptions, mComplete, FResult.Checks);
  FResult.Reduced := mComplete;
  if mReduced <> FText then
  begin
    FText := mReduced;
    Include(FResult.Applied, TMinimalCaseStep.Reduce);
  end;
end;

/// <summary>Zeichenketten: erst alle, sonst alle ohne Formatketten (die Regel hängt vielleicht am Inhalt). Die
/// Formatketten stehen dann im Original da, die Stufe also auch in Kept.</summary>
procedure TCaseRun.ScrubStrings;
var
  mAll, mFormats: string;
begin
  mAll := TMinimalCaseNeutralizer.ScrubStrings(FText, False);
  if mAll = FText then
  begin
    Exit;
  end;
  if Passes(mAll) then
  begin
    FText := mAll;
    Include(FResult.Applied, TMinimalCaseStep.Strings);
    Exit;
  end;
  mFormats := TMinimalCaseNeutralizer.ScrubStrings(FText, True);
  if (mFormats <> FText) and (mFormats <> mAll) and Passes(mFormats) then
  begin
    FText := mFormats;
    Include(FResult.Applied, TMinimalCaseStep.Strings);
  end;
  Include(FResult.Kept, TMinimalCaseStep.Strings);
end;

/// <summary>Kommentare, Zeichenketten und Namen. Bedingungssymbole und Dateinamen sind ein eigener Schritt von Names:
/// Hängt die Regel an einem davon, werden die übrigen Namen trotzdem neutral und umgekehrt.</summary>
procedure TCaseRun.Neutralize;
begin
  TryStep(TMinimalCaseStep.Comments, TMinimalCaseNeutralizer.StripComments(FText));
  ScrubStrings;
  TryStep(TMinimalCaseStep.Names, TMinimalCaseDirectives.Rename(FText));
  TryStep(TMinimalCaseStep.Names, TMinimalCaseNeutralizer.RenameNames(FText, FIsLibrary));
end;

function TCaseRun.Finish: TMinimalCaseResult;
begin
  FResult.Text := FText;
  FResult.Lines := TMinimalCase.LineCount(FText);
  Result := FResult;
end;

{ TMinimalCase }

class function TMinimalCase.LineCount(const AText: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  if AText = '' then
  begin
    Exit;
  end;
  Result := 1;
  for mIndex := 1 to Length(AText) do
  begin
    if (AText[mIndex] = #10) and (mIndex < Length(AText)) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TMinimalCase.Build(const AText: string; const ACheck: TMinimalCaseCheck;
  const AStubber: TMinimalCaseStubber; const AIsLibrary: TMinimalCaseIsLibraryName;
  const AOptions: TMinimalCaseOptions): TMinimalCaseResult;
var
  mRun: TCaseRun;
begin
  mRun := TCaseRun.Create(AText, ACheck, AIsLibrary);
  try
    if mRun.Start(AStubber) then
    begin
      mRun.Reduce(AOptions);
      if AOptions.Neutralize then
      begin
        mRun.Neutralize;
      end;
    end;
    Result := mRun.Finish;
  finally
    mRun.Free;
  end;
end;

end.
