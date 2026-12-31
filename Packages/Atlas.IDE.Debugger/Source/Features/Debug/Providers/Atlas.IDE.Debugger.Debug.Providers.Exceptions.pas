/// <summary>Logik der Exceptions für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Bereichs Exceptions für das Hosting (#3093): füllt TAtlasDebugExceptionsLogic aus Root und legt sie in
/// TAtlasDebugExceptionsSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.Exceptions;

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
  Atlas.IDE.Debugger.Debug.Internals.ExceptionCapture,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionDialog,
  Atlas.IDE.Debugger.Debug.Internals.ExceptionDialogFlow,
  Atlas.IDE.Debugger.Debug.Internals.Exceptions;

procedure FillExceptionsLogicPart1(var ALogic: TAtlasDebugExceptionsLogic);
begin
  ALogic.NewHistory :=
    function: IAtlasDebugExceptionHistory
    begin
      Result := TAtlasDebugExceptionHistory.Create;
    end;
  ALogic.ExceptionKey :=
    function(const AException: TAtlasDebugException): string
    begin
      Result := AException.Key;
    end;
  ALogic.ExceptionLocation :=
    function(const AException: TAtlasDebugException): string
    begin
      Result := AException.LocationText;
    end;
  ALogic.ExceptionThread :=
    function(const AException: TAtlasDebugException; const AMainLabel: string): string
    begin
      Result := AException.ThreadText(AMainLabel);
    end;
  ALogic.ExceptionCopyText :=
    function(const AException: TAtlasDebugException): string
    begin
      Result := AException.CopyText;
    end;
  ALogic.ExceptionMatches :=
    function(const AException: TAtlasDebugException; const AClass: string; const AWords: TArray<string>): Boolean
    begin
      Result := AException.Matches(AClass, AWords);
    end;
  ALogic.FilterWords :=
    function(const AText: string): TArray<string>
    begin
      Result := TAtlasDebugException.FilterWords(AText);
    end;
  ALogic.ParseStatus :=
    function(const AText: string; out AClass, AMessage: string): Boolean
    begin
      Result := TAtlasDebugExceptionText.Parse(AText, AClass, AMessage);
    end;
  ALogic.RecognizeDialog :=
    function(const ATexts, AButtons: TArray<string>): TAtlasDebugDialogScan
    begin
      Result := TAtlasDebugExceptionDialog.Recognize(ATexts, AButtons);
    end;
end;

procedure FillExceptionsLogicPart2(var ALogic: TAtlasDebugExceptionsLogic);
begin
  ALogic.ScansOpen :=
    function(AVisible, AMainForm, AArmed, AModal: Boolean): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.ScansOpen(AVisible, AMainForm, AArmed, AModal);
    end;
  ALogic.ScansHidden :=
    function(AVisible, AMainForm, AModal: Boolean): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.ScansHidden(AVisible, AMainForm, AModal);
    end;
  ALogic.MayHide :=
    function(AArmed, AHidden: Boolean): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.MayHide(AArmed, AHidden);
    end;
  ALogic.TimedOut :=
    function(AArmed: Boolean; ANow, AStartedAt, AWatch: UInt64): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.TimedOut(AArmed, ANow, AStartedAt, AWatch);
    end;
  ALogic.CanClick :=
    function(AFound: Boolean; AIndex, ACount: Integer): Boolean
    begin
      Result := TAtlasExceptionDialogFlow.CanClick(AFound, AIndex, ACount);
    end;
  ALogic.ClassOrFallback :=
    function(const AClass: string; AFault: Boolean; const AFaultText, AUnknownText: string): string
    begin
      Result := TAtlasDebugCapture.ClassOrFallback(AClass, AFault, AFaultText, AUnknownText);
    end;
  ALogic.ApplyFrames :=
    procedure(var AException: TAtlasDebugException; const AFrames: TAtlasDebugFrames; AJustMyCode: Boolean)
    begin
      TAtlasDebugCapture.ApplyFrames(AException, AFrames, AJustMyCode);
    end;
  ALogic.ResumeOf :=
    function(AAuto: TAtlasDebugAutoContinue; AHasDialog: Boolean): TAtlasDebugCaptureResume
    begin
      Result := TAtlasDebugCapture.Resume(AAuto, AHasDialog);
    end;
  ALogic.CanIgnoreLocation :=
    function(const AProject, AFileName: string; ALine: Integer): Boolean
    begin
      Result := TAtlasDebugCapture.CanIgnoreLocation(AProject, AFileName, ALine);
    end;
end;

procedure FillExceptionsLogicPart3(var ALogic: TAtlasDebugExceptionsLogic);
begin
  ALogic.ResetCapture :=
    procedure(var AState: TAtlasDebugCaptureState)
    begin
      AState.Reset;
    end;
  ALogic.OpenCapture :=
    procedure(var AState: TAtlasDebugCaptureState)
    begin
      AState.Open;
    end;
  ALogic.ForceCapture :=
    procedure(var AState: TAtlasDebugCaptureState)
    begin
      AState.Force;
    end;
  ALogic.TakeCapture :=
    function(var AState: TAtlasDebugCaptureState): Boolean
    begin
      Result := AState.Take;
    end;
  ALogic.RetryCaptureStack :=
    function(var AState: TAtlasDebugCaptureState; AMax: Integer): Boolean
    begin
      Result := AState.RetryStack(AMax);
    end;
end;

function ExceptionsLogic: TAtlasDebugExceptionsLogic;
begin
  Result := Default(TAtlasDebugExceptionsLogic);
  FillExceptionsLogicPart1(Result);
  FillExceptionsLogicPart2(Result);
  FillExceptionsLogicPart3(Result);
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
