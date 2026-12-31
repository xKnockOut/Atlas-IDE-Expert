/// <summary>Stellt die Rechnungen und die Sitzung der Mehrfachmarken als IAtlasMultiCursorRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.MultiCursor.Internals.Keys, .Wrap, .Box und .Sequence und die Sitzung
/// (Atlas.IDE.Editor.MultiCursor.Internals.Session) als IAtlasMultiCursorRules bzw. IAtlasMultiCursorSession für den
/// Editorteil bereit (#589, #672); die Composition reicht sie beim Anmelden an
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
    function SequenceStart(const ASelected: string; out AStart: Int64): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasMultiCursorRules; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.MultiCursor.Internals.Keys,
  Atlas.IDE.Editor.MultiCursor.Internals.Wrap,
  Atlas.IDE.Editor.MultiCursor.Internals.Box,
  Atlas.IDE.Editor.MultiCursor.Internals.Sequence,
  Atlas.IDE.Editor.MultiCursor.Internals.Session;

type
  /// <summary>Sitzung als Vertrag; besitzt die Sitzung der Root.</summary>
  TSessionHandle = class(TInterfacedObject, IAtlasMultiCursorSession)
  private
    FSession: TAtlasMultiCursorSession;
  public
    constructor Create(const AOnFinish, AOnRefresh: TProc);
    destructor Destroy; override;
    function Active: Boolean;
    function Count: Integer;
    function FileName: string;
    function ShowsFile(const AFileName: string): Boolean;
    procedure Finish;
    function LineText(ALine: Integer): string;
    procedure BufferChanged;
    procedure SyncMain;
    procedure DoEdit(const ASurface: IAtlasEditSurface; AKind: TAtlasCaretEditKind; const AInsert: string);
    function DoWrap(const ASurface: IAtlasEditSurface; AOpen: Char; const AChars: string): Boolean;
    procedure DoMove(const ASurface: IAtlasEditSurface; AMove: TAtlasCaretMove; AExtend: Boolean);
    function Selected(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
    procedure DoPaste(const ASurface: IAtlasEditSurface; const AClipboard: string);
    procedure DoSkip(const ASurface: IAtlasEditSurface);
    function Next(const ASurface: IAtlasEditSurface): Boolean;
    function LineEnds(const ASurface: IAtlasEditSurface): Boolean;
    function Vertical(const ASurface: IAtlasEditSurface; AUp: Boolean): Boolean;
    function Toggle(const ASurface: IAtlasEditSurface; const AFileName: string; ALine, ACharacter: Integer): Boolean;
    function Place(const ASurface: IAtlasEditSurface; const ACarets: TAtlasCarets): Boolean;
    function Surface: IAtlasEditSurface;
    function Carets: TAtlasCarets;
    function Writing: Boolean;
  end;

{ TSessionHandle }

constructor TSessionHandle.Create(const AOnFinish, AOnRefresh: TProc);
begin
  inherited Create;
  FSession := TAtlasMultiCursorSession.Create(AOnFinish, AOnRefresh);
end;

destructor TSessionHandle.Destroy;
begin
  FreeAndNil(FSession);
  inherited;
end;

function TSessionHandle.Active: Boolean;
begin
  Result := FSession.Active;
end;

function TSessionHandle.Count: Integer;
begin
  Result := FSession.Count;
end;

function TSessionHandle.FileName: string;
begin
  Result := FSession.FileName;
end;

function TSessionHandle.ShowsFile(const AFileName: string): Boolean;
begin
  Result := FSession.ShowsFile(AFileName);
end;

procedure TSessionHandle.Finish;
begin
  FSession.Finish;
end;

function TSessionHandle.LineText(ALine: Integer): string;
begin
  Result := FSession.LineText(ALine);
end;

procedure TSessionHandle.BufferChanged;
begin
  FSession.BufferChanged;
end;

procedure TSessionHandle.SyncMain;
begin
  FSession.SyncMain;
end;

procedure TSessionHandle.DoEdit(const ASurface: IAtlasEditSurface; AKind: TAtlasCaretEditKind; const AInsert: string);
begin
  FSession.DoEdit(ASurface, AKind, AInsert);
end;

function TSessionHandle.DoWrap(const ASurface: IAtlasEditSurface; AOpen: Char; const AChars: string): Boolean;
begin
  Result := FSession.DoWrap(ASurface, AOpen, AChars);
end;

procedure TSessionHandle.DoMove(const ASurface: IAtlasEditSurface; AMove: TAtlasCaretMove; AExtend: Boolean);
begin
  FSession.DoMove(ASurface, AMove, AExtend);
end;

function TSessionHandle.Selected(const ASurface: IAtlasEditSurface; out AText: string): Boolean;
begin
  Result := FSession.Selected(ASurface, AText);
end;

procedure TSessionHandle.DoPaste(const ASurface: IAtlasEditSurface; const AClipboard: string);
begin
  FSession.DoPaste(ASurface, AClipboard);
end;

procedure TSessionHandle.DoSkip(const ASurface: IAtlasEditSurface);
begin
  FSession.DoSkip(ASurface);
end;

function TSessionHandle.Next(const ASurface: IAtlasEditSurface): Boolean;
begin
  Result := FSession.Next(ASurface);
end;

function TSessionHandle.LineEnds(const ASurface: IAtlasEditSurface): Boolean;
begin
  Result := FSession.LineEnds(ASurface);
end;

function TSessionHandle.Vertical(const ASurface: IAtlasEditSurface; AUp: Boolean): Boolean;
begin
  Result := FSession.Vertical(ASurface, AUp);
end;

function TSessionHandle.Toggle(const ASurface: IAtlasEditSurface; const AFileName: string; ALine,
  ACharacter: Integer): Boolean;
begin
  Result := FSession.Toggle(ASurface, AFileName, ALine, ACharacter);
end;

function TSessionHandle.Place(const ASurface: IAtlasEditSurface; const ACarets: TAtlasCarets): Boolean;
begin
  Result := FSession.Place(ASurface, ACarets);
end;

function TSessionHandle.Surface: IAtlasEditSurface;
begin
  Result := FSession.Surface;
end;

function TSessionHandle.Carets: TAtlasCarets;
begin
  Result := FSession.Carets;
end;

function TSessionHandle.Writing: Boolean;
begin
  Result := FSession.Writing;
end;

{ TAtlasMultiCursorRules }

class function TAtlasMultiCursorRules.New: IAtlasMultiCursorRules;
begin
  Result := TAtlasMultiCursorRules.Create;
end;

function TAtlasMultiCursorRules.NewSession(const AOnFinish, AOnRefresh: TProc): IAtlasMultiCursorSession;
begin
  Result := TSessionHandle.Create(AOnFinish, AOnRefresh);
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

function TAtlasMultiCursorRules.SequenceStart(const ASelected: string; out AStart: Int64): Boolean;
begin
  Result := TAtlasCaretSequence.StartOf(ASelected, AStart);
end;

end.
