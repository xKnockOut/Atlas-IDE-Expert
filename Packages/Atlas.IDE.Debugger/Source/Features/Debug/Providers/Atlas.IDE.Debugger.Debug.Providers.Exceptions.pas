/// <summary>Logik der Exceptions für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Exceptions;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugExceptionsLogic um.</summary>
  TAtlasDebugExceptionsLogic = class(TInterfacedObject, IAtlasDebugExceptionsLogic)
  public
    /// <inheritdoc/>
    function NewHistory: IAtlasDebugExceptionHistory;
    /// <inheritdoc/>
    function ExceptionKey(const AException: TAtlasDebugException): string;
    /// <inheritdoc/>
    function ExceptionLocation(const AException: TAtlasDebugException): string;
    /// <inheritdoc/>
    function ExceptionThread(const AException: TAtlasDebugException; const AMainLabel: string): string;
    /// <inheritdoc/>
    function ExceptionCopyText(const AException: TAtlasDebugException): string;
    /// <inheritdoc/>
    function ExceptionMatches(const AException: TAtlasDebugException; const AClass: string;
      const AWords: TArray<string>): Boolean;
    /// <inheritdoc/>
    function FilterWords(const AText: string): TArray<string>;
    /// <inheritdoc/>
    function ParseStatus(const AText: string; out AClass, AMessage: string): Boolean;
    /// <inheritdoc/>
    function RecognizeDialog(const ATexts, AButtons: TArray<string>): TAtlasDebugDialogScan;
    /// <inheritdoc/>
    function ScansOpen(AVisible, AMainForm, AArmed, AModal: Boolean): Boolean;
    /// <inheritdoc/>
    function ScansHidden(AVisible, AMainForm, AModal: Boolean): Boolean;
    /// <inheritdoc/>
    function MayHide(AArmed, AHidden: Boolean): Boolean;
    /// <inheritdoc/>
    function TimedOut(AArmed: Boolean; ANow, AStartedAt, AWatch: UInt64): Boolean;
    /// <inheritdoc/>
    function CanClick(AFound: Boolean; AIndex, ACount: Integer): Boolean;
    /// <inheritdoc/>
    function ClassOrFallback(const AClass: string; AFault: Boolean; const AFaultText, AUnknownText: string): string;
    /// <inheritdoc/>
    procedure ApplyFrames(var AException: TAtlasDebugException; const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean);
    /// <inheritdoc/>
    function ResumeOf(AAuto: TAtlasDebugAutoContinue; AHasDialog: Boolean): TAtlasDebugCaptureResume;
    /// <inheritdoc/>
    function CanIgnoreLocation(const AProject, AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    procedure ResetCapture(var AState: TAtlasDebugCaptureState);
    /// <inheritdoc/>
    procedure OpenCapture(var AState: TAtlasDebugCaptureState);
    /// <inheritdoc/>
    procedure ForceCapture(var AState: TAtlasDebugCaptureState);
    /// <inheritdoc/>
    function TakeCapture(var AState: TAtlasDebugCaptureState): Boolean;
    /// <inheritdoc/>
    function RetryCaptureStack(var AState: TAtlasDebugCaptureState; AMax: Integer): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.ExceptionCapture,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionDialog,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionDialogFlow,
  Atlas.IDE.Debugger.Debug.Internals.Exceptions;

{ TAtlasDebugExceptionsLogic }

function TAtlasDebugExceptionsLogic.NewHistory: IAtlasDebugExceptionHistory;
begin
  Result := TAtlasDebugExceptionHistory.Create;
end;

function TAtlasDebugExceptionsLogic.ExceptionKey(const AException: TAtlasDebugException): string;
begin
  Result := AException.Key;
end;

function TAtlasDebugExceptionsLogic.ExceptionLocation(const AException: TAtlasDebugException): string;
begin
  Result := AException.LocationText;
end;

function TAtlasDebugExceptionsLogic.ExceptionThread(const AException: TAtlasDebugException;
  const AMainLabel: string): string;
begin
  Result := AException.ThreadText(AMainLabel);
end;

function TAtlasDebugExceptionsLogic.ExceptionCopyText(const AException: TAtlasDebugException): string;
begin
  Result := AException.CopyText;
end;

function TAtlasDebugExceptionsLogic.ExceptionMatches(const AException: TAtlasDebugException; const AClass: string;
  const AWords: TArray<string>): Boolean;
begin
  Result := AException.Matches(AClass, AWords);
end;

function TAtlasDebugExceptionsLogic.FilterWords(const AText: string): TArray<string>;
begin
  Result := TAtlasDebugException.FilterWords(AText);
end;

function TAtlasDebugExceptionsLogic.ParseStatus(const AText: string; out AClass, AMessage: string): Boolean;
begin
  Result := TAtlasDebugExceptionText.Parse(AText, AClass, AMessage);
end;

function TAtlasDebugExceptionsLogic.RecognizeDialog(const ATexts, AButtons: TArray<string>): TAtlasDebugDialogScan;
begin
  Result := TAtlasDebugExceptionDialog.Recognize(ATexts, AButtons);
end;

function TAtlasDebugExceptionsLogic.ScansOpen(AVisible, AMainForm, AArmed, AModal: Boolean): Boolean;
begin
  Result := TAtlasExceptionDialogFlow.ScansOpen(AVisible, AMainForm, AArmed, AModal);
end;

function TAtlasDebugExceptionsLogic.ScansHidden(AVisible, AMainForm, AModal: Boolean): Boolean;
begin
  Result := TAtlasExceptionDialogFlow.ScansHidden(AVisible, AMainForm, AModal);
end;

function TAtlasDebugExceptionsLogic.MayHide(AArmed, AHidden: Boolean): Boolean;
begin
  Result := TAtlasExceptionDialogFlow.MayHide(AArmed, AHidden);
end;

function TAtlasDebugExceptionsLogic.TimedOut(AArmed: Boolean; ANow, AStartedAt, AWatch: UInt64): Boolean;
begin
  Result := TAtlasExceptionDialogFlow.TimedOut(AArmed, ANow, AStartedAt, AWatch);
end;

function TAtlasDebugExceptionsLogic.CanClick(AFound: Boolean; AIndex, ACount: Integer): Boolean;
begin
  Result := TAtlasExceptionDialogFlow.CanClick(AFound, AIndex, ACount);
end;

function TAtlasDebugExceptionsLogic.ClassOrFallback(const AClass: string; AFault: Boolean;
  const AFaultText, AUnknownText: string): string;
begin
  Result := TAtlasDebugCapture.ClassOrFallback(AClass, AFault, AFaultText, AUnknownText);
end;

procedure TAtlasDebugExceptionsLogic.ApplyFrames(var AException: TAtlasDebugException;
  const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean);
begin
  TAtlasDebugCapture.ApplyFrames(AException, AFrames, AJustMyCode);
end;

function TAtlasDebugExceptionsLogic.ResumeOf(AAuto: TAtlasDebugAutoContinue;
  AHasDialog: Boolean): TAtlasDebugCaptureResume;
begin
  Result := TAtlasDebugCapture.Resume(AAuto, AHasDialog);
end;

function TAtlasDebugExceptionsLogic.CanIgnoreLocation(const AProject, AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasDebugCapture.CanIgnoreLocation(AProject, AFileName, ALine);
end;

procedure TAtlasDebugExceptionsLogic.ResetCapture(var AState: TAtlasDebugCaptureState);
begin
  AState.Reset;
end;

procedure TAtlasDebugExceptionsLogic.OpenCapture(var AState: TAtlasDebugCaptureState);
begin
  AState.Open;
end;

procedure TAtlasDebugExceptionsLogic.ForceCapture(var AState: TAtlasDebugCaptureState);
begin
  AState.Force;
end;

function TAtlasDebugExceptionsLogic.TakeCapture(var AState: TAtlasDebugCaptureState): Boolean;
begin
  Result := AState.Take;
end;

function TAtlasDebugExceptionsLogic.RetryCaptureStack(var AState: TAtlasDebugCaptureState; AMax: Integer): Boolean;
begin
  Result := AState.RetryStack(AMax);
end;

end.
