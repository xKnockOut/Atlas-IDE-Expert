/// <summary>Stellt die Rechnungen und die Sitzung der Mehrfachmarken (#589) und des Umschließens (#672) als
/// IAtlasMultiCursorRules bereit.</summary>
/// <remarks>
/// Rechnungen: Atlas.IDE.Editor.MultiCursor.Internals.Keys, .Wrap, .Box und .Sequence; die Sitzung ist
/// TAtlasMultiCursorSession. Die Composition reicht die Regeln beim Anmelden an
/// Atlas.IDE.Editor.MultiCursor.Hosting.Editor und .Hosting.Wrap.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Providers.Rules;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.MultiCursor.Contract;

type
  TAtlasMultiCursorRules = class(TInterfacedObject, IAtlasMultiCursorRules)
  public
    /// <inheritdoc/>
    function NewSession(const AOnFinish, AOnRefresh: TProc): IAtlasMultiCursorSession;
    /// <inheritdoc/>
    function Command(AKey: Word; AShift: TShiftState): TAtlasMultiCursorKeyCommand;
    /// <inheritdoc/>
    function Chord(var AChord: Boolean; AKey: Word; AShift: TShiftState; ASkipKey: Integer):
      TAtlasMultiCursorKeyAction;
    /// <inheritdoc/>
    function Compose(var AHigh: Char; ATyped: Char; out AText: string): Boolean;
    /// <inheritdoc/>
    function IsControlChar(ATyped: Char): Boolean;
    /// <inheritdoc/>
    function ClickWanted(AShift: TShiftState; ACtrl, AEnabled: Boolean): Boolean;
    /// <inheritdoc/>
    function WrapChars(const AChars: string): string;
    /// <inheritdoc/>
    function WrapAccepts(AChar: Char; const AChars: string): Boolean;
    /// <inheritdoc/>
    function WrapRanges(const ALines: TArray<string>; const ABlock: TAtlasWrapBlock;
      ATabWidth: Integer): TArray<TLspRange>;
    /// <inheritdoc/>
    function Wrap(const ALines: TArray<string>; const ARanges: TArray<TLspRange>; AOpen: Char; const AChars: string;
      out AResult: TAtlasWrapResult): Boolean;
    /// <inheritdoc/>
    function Box(const ALines: TArray<string>; const ABox: TAtlasCaretBox; ATabWidth: Integer;
      AShortLines: TAtlasBoxShortLines): TAtlasCarets;
    /// <inheritdoc/>
    function BoxMoved(const ABox: TAtlasCaretBox; AMove: TAtlasCaretMove; ALineCount: Integer): TAtlasCaretBox;
    /// <inheritdoc/>
    function Sequence(const AInput: TAtlasCaretSequenceInput; out AValues: TArray<string>;
      out APasteText: string): Boolean;
    /// <inheritdoc/>
    function SequenceNumbers(const AStartText, AStepText: string; out AStart, AStep: Int64): Boolean;
    /// <inheritdoc/>
    function SequenceStart(const ASelected: string; out AStart: Int64): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasMultiCursorRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.MultiCursor.Internals.Keys,
  Atlas.IDE.Editor.MultiCursor.Internals.Wrap,
  Atlas.IDE.Editor.MultiCursor.Internals.Box,
  Atlas.IDE.Editor.MultiCursor.Internals.Sequence,
  Atlas.IDE.Editor.MultiCursor.Internals.Session;

{ TAtlasMultiCursorRules }

class function TAtlasMultiCursorRules.New: IAtlasMultiCursorRules;
begin
  Result := TAtlasMultiCursorRules.Create;
end;

function TAtlasMultiCursorRules.NewSession(const AOnFinish, AOnRefresh: TProc): IAtlasMultiCursorSession;
begin
  Result := TAtlasMultiCursorSession.Create(AOnFinish, AOnRefresh);
end;

function TAtlasMultiCursorRules.Command(AKey: Word; AShift: TShiftState): TAtlasMultiCursorKeyCommand;
begin
  Result := TAtlasMultiCursorKeys.Command(AKey, AShift);
end;

function TAtlasMultiCursorRules.Chord(var AChord: Boolean; AKey: Word; AShift: TShiftState; ASkipKey: Integer):
  TAtlasMultiCursorKeyAction;
begin
  Result := TAtlasMultiCursorKeys.Chord(AChord, AKey, AShift, ASkipKey);
end;

function TAtlasMultiCursorRules.Compose(var AHigh: Char; ATyped: Char; out AText: string): Boolean;
begin
  Result := TAtlasMultiCursorKeys.Compose(AHigh, ATyped, AText);
end;

function TAtlasMultiCursorRules.IsControlChar(ATyped: Char): Boolean;
begin
  Result := TAtlasMultiCursorKeys.IsControlChar(ATyped);
end;

function TAtlasMultiCursorRules.ClickWanted(AShift: TShiftState; ACtrl, AEnabled: Boolean): Boolean;
begin
  Result := TAtlasMultiCursorKeys.ClickWanted(AShift, ACtrl, AEnabled);
end;

function TAtlasMultiCursorRules.WrapChars(const AChars: string): string;
begin
  Result := TAtlasWrapSelection.Normalize(AChars);
end;

function TAtlasMultiCursorRules.WrapAccepts(AChar: Char; const AChars: string): Boolean;
begin
  Result := TAtlasWrapSelection.Accepts(AChar, AChars);
end;

function TAtlasMultiCursorRules.WrapRanges(const ALines: TArray<string>; const ABlock: TAtlasWrapBlock;
  ATabWidth: Integer): TArray<TLspRange>;
begin
  Result := TAtlasWrapSelection.RangesOf(ALines, ABlock, ATabWidth);
end;

function TAtlasMultiCursorRules.Wrap(const ALines: TArray<string>; const ARanges: TArray<TLspRange>; AOpen: Char;
  const AChars: string; out AResult: TAtlasWrapResult): Boolean;
begin
  Result := TAtlasWrapSelection.Wrap(ALines, ARanges, AOpen, AChars, AResult);
end;

function TAtlasMultiCursorRules.Box(const ALines: TArray<string>; const ABox: TAtlasCaretBox; ATabWidth: Integer;
  AShortLines: TAtlasBoxShortLines): TAtlasCarets;
begin
  Result := TAtlasCaretBoxes.Carets(ALines, ABox, ATabWidth, AShortLines);
end;

function TAtlasMultiCursorRules.BoxMoved(const ABox: TAtlasCaretBox; AMove: TAtlasCaretMove;
  ALineCount: Integer): TAtlasCaretBox;
begin
  Result := TAtlasCaretBoxes.Moved(ABox, AMove, ALineCount);
end;

function TAtlasMultiCursorRules.Sequence(const AInput: TAtlasCaretSequenceInput; out AValues: TArray<string>;
  out APasteText: string): Boolean;
begin
  Result := TAtlasCaretSequence.Texts(AInput.Count, AInput.Start, AInput.Step, AInput.Format, AInput.Reverse,
    AValues);
  APasteText := TAtlasCaretSequence.PasteText(AValues);
end;

function TAtlasMultiCursorRules.SequenceNumbers(const AStartText, AStepText: string; out AStart,
  AStep: Int64): Boolean;
begin
  Result := TAtlasCaretSequence.Numbers(AStartText, AStepText, AStart, AStep);
end;

function TAtlasMultiCursorRules.SequenceStart(const ASelected: string; out AStart: Int64): Boolean;
begin
  Result := TAtlasCaretSequence.StartOf(ASelected, AStart);
end;

end.
