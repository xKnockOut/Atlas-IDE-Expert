unit Atlas.IDE.Debugger.Debug.Composition.Exceptions;

// Logik des Bereichs Exceptions für das Hosting (#3093): füllt TAtlasDebugExceptionsLogic aus Root und legt sie in
// TAtlasDebugExceptionsSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

/// <summary>Logik aus Root.</summary>
function ExceptionsLogic: TAtlasDebugExceptionsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseExceptionsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseExceptionsLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.ExceptionCapture,
  Atlas.IDE.Debugger.Debug.ExceptionDialog,
  Atlas.IDE.Debugger.Debug.ExceptionDialogFlow,
  Atlas.IDE.Debugger.Debug.Exceptions;

function ExceptionsLogic: TAtlasDebugExceptionsLogic;
begin
  Result.NewHistory :=
    function: IAtlasDebugExceptionHistory
    begin
      Result := TAtlasDebugExceptionHistory.Create;
    end;
  Result.ExceptionKey :=
    function(const AException: TAtlasDebugException): string
    begin
      Result := AException.Key;
    end;
  Result.ExceptionLocation :=
    function(const AException: TAtlasDebugException): string
    begin
      Result := AException.LocationText;
    end;
  Result.ExceptionThread :=
    function(const AException: TAtlasDebugException; const AMainLabel: string): string
    begin
      Result := AException.ThreadText(AMainLabel);
    end;
  Result.ExceptionCopyText :=
    function(const AException: TAtlasDebugException): string
    begin
      Result := AException.CopyText;
    end;
  Result.ExceptionMatches :=
    function(const AException: TAtlasDebugException; const AClass: string; const AWords: TArray<string>): Boolean
    begin
      Result := AException.Matches(AClass, AWords);
    end;
  Result.FilterWords :=
    function(const AText: string): TArray<string>
    begin
      Result := TAtlasDebugException.FilterWords(AText);
    end;
  Result.ParseStatus :=
    function(const AText: string; out AClass, AMessage: string): Boolean
    begin
      Result := TAtlasDebugExceptionText.Parse(AText, AClass, AMessage);
    end;
  Result.RecognizeDialog :=
    function(const ATexts, AButtons: TArray<string>): TAtlasDebugDialogScan
    begin
      Result := TAtlasDebugExceptionDialog.Recognize(ATexts, AButtons);
    end;
  Result.ScansOpen :=
    function(AVisible, AMainForm, AArmed, AModal: Boolean): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.ScansOpen(AVisible, AMainForm, AArmed, AModal);
    end;
  Result.ScansHidden :=
    function(AVisible, AMainForm, AModal: Boolean): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.ScansHidden(AVisible, AMainForm, AModal);
    end;
  Result.MayHide :=
    function(AArmed, AHidden: Boolean): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.MayHide(AArmed, AHidden);
    end;
  Result.TimedOut :=
    function(AArmed: Boolean; ANow, AStartedAt, AWatch: UInt64): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.TimedOut(AArmed, ANow, AStartedAt, AWatch);
    end;
  Result.CanClick :=
    function(AFound: Boolean; AIndex, ACount: Integer): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.CanClick(AFound, AIndex, ACount);
    end;
  Result.ClassOrFallback :=
    function(const AClass: string; AFault: Boolean; const AFaultText, AUnknownText: string): string
    begin
      Result := TAtlasDebugCapture.ClassOrFallback(AClass, AFault, AFaultText, AUnknownText);
    end;
  Result.ApplyFrames :=
    procedure(var AException: TAtlasDebugException; const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean)
    begin
      TAtlasDebugCapture.ApplyFrames(AException, AFrames, AJustMyCode);
    end;
  Result.ResumeOf :=
    function(AAuto: TAtlasDebugAutoContinue; AHasDialog: Boolean): TAtlasDebugCaptureResume
    begin
      Result := TAtlasDebugCapture.Resume(AAuto, AHasDialog);
    end;
  Result.CanIgnoreLocation :=
    function(const AProject, AFileName: string; ALine: Integer): Boolean
    begin
      Result := TAtlasDebugCapture.CanIgnoreLocation(AProject, AFileName, ALine);
    end;
  Result.ResetCapture :=
    procedure(var AState: TAtlasDebugCaptureState)
    begin
      AState.Reset;
    end;
  Result.OpenCapture :=
    procedure(var AState: TAtlasDebugCaptureState)
    begin
      AState.Open;
    end;
  Result.ForceCapture :=
    procedure(var AState: TAtlasDebugCaptureState)
    begin
      AState.Force;
    end;
  Result.TakeCapture :=
    function(var AState: TAtlasDebugCaptureState): Boolean
    begin
      Result := AState.Take;
    end;
  Result.RetryCaptureStack :=
    function(var AState: TAtlasDebugCaptureState; AMax: Integer): Boolean
    begin
      Result := AState.RetryStack(AMax);
    end;
end;

procedure UseExceptionsLogic;
begin
  TAtlasDebugExceptionsSlot.Use(ExceptionsLogic);
end;

procedure ReleaseExceptionsLogic;
begin
  TAtlasDebugExceptionsSlot.Release;
end;

end.
