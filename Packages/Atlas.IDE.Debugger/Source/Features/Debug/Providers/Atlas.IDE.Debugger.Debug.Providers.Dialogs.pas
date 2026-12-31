/// <summary>Logik der Debugger-Dialoge und des Verlaufs der Ausdrücke für das Hosting, umgesetzt mit den Internals des
/// Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.Dialogs;

interface

uses
  System.Types,
  Atlas.IDE.Debugger.Debug.Contract.Dialogs;

type
  /// <summary>Setzt IAtlasDebugDialogsLogic um.</summary>
  TAtlasDebugDialogsLogic = class(TInterfacedObject, IAtlasDebugDialogsLogic)
  public
    /// <inheritdoc/>
    function DialogOf(const AClassName, ACaption: string): TAtlasDebugDialog;
    /// <inheritdoc/>
    function FieldOf(ADialog: TAtlasDebugDialog; const ALabel: string): TAtlasDebugField;
    /// <inheritdoc/>
    function Completes(AField: TAtlasDebugField): Boolean;
    /// <inheritdoc/>
    function ScopeLine(const ALineText: string): Integer;
    /// <inheritdoc/>
    function PrefixAt(const AText: string; ACaret: Integer): string;
    /// <inheritdoc/>
    function OpensAfter(const AOld, ANew: string; ACaret: Integer): Boolean;
    /// <inheritdoc/>
    function NearestLabel(const ALabels: TAtlasDialogLabels; const AOwn: TRect): string;
    /// <inheritdoc/>
    function AllSelected(const AText: string; AStart, AStop: Integer): Boolean;
    /// <inheritdoc/>
    function MemberTrigger(const AText: string; ACharacter: Integer; const APrefix: string): Boolean;
    /// <inheritdoc/>
    function Follow(AHistoryMode, ASameWord, ANeedsQuery: Boolean): TAtlasDialogFollow;
    /// <inheritdoc/>
    function WantsKey(const AInput: TAtlasDialogKeyInput): Boolean;
    /// <inheritdoc/>
    function Commit(const AText: string; ACaret, AWordStart: Integer; const AInsert: string;
      AHistoryMode: Boolean): TAtlasDialogCommit;
    /// <inheritdoc/>
    function NewHistory(ALimit: Integer): IAtlasExpressionHistory;
    /// <inheritdoc/>
    function NewUserFile(const AFileName: string): IAtlasDebugUserFile;
    /// <inheritdoc/>
    function NewStore(const AFileName, AWhat: string; ALimit: Integer): IAtlasExpressionStore;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.DialogCompletion,
  Atlas.IDE.Debugger.Debug.Internals.DialogInput,
  Atlas.IDE.Debugger.Debug.Internals.ExpressionStore,
  Atlas.IDE.Debugger.Debug.Internals.UserFile;

{ TAtlasDebugDialogsLogic }

function TAtlasDebugDialogsLogic.DialogOf(const AClassName, ACaption: string): TAtlasDebugDialog;
begin
  Result := TAtlasDebugDialogs.DialogOf(AClassName, ACaption);
end;

function TAtlasDebugDialogsLogic.FieldOf(ADialog: TAtlasDebugDialog; const ALabel: string): TAtlasDebugField;
begin
  Result := TAtlasDebugDialogs.FieldOf(ADialog, ALabel);
end;

function TAtlasDebugDialogsLogic.Completes(AField: TAtlasDebugField): Boolean;
begin
  Result := TAtlasDebugDialogs.Completes(AField);
end;

function TAtlasDebugDialogsLogic.ScopeLine(const ALineText: string): Integer;
begin
  Result := TAtlasDebugDialogs.ScopeLine(ALineText);
end;

function TAtlasDebugDialogsLogic.PrefixAt(const AText: string; ACaret: Integer): string;
begin
  Result := TAtlasExpressionEdit.PrefixAt(AText, ACaret);
end;

function TAtlasDebugDialogsLogic.OpensAfter(const AOld, ANew: string; ACaret: Integer): Boolean;
begin
  Result := TAtlasExpressionEdit.OpensAfter(AOld, ANew, ACaret);
end;

function TAtlasDebugDialogsLogic.NearestLabel(const ALabels: TAtlasDialogLabels; const AOwn: TRect): string;
begin
  Result := TAtlasDialogInput.NearestLabel(ALabels, AOwn);
end;

function TAtlasDebugDialogsLogic.AllSelected(const AText: string; AStart, AStop: Integer): Boolean;
begin
  Result := TAtlasDialogInput.AllSelected(AText, AStart, AStop);
end;

function TAtlasDebugDialogsLogic.MemberTrigger(const AText: string; ACharacter: Integer;
  const APrefix: string): Boolean;
begin
  Result := TAtlasDialogInput.MemberTrigger(AText, ACharacter, APrefix);
end;

function TAtlasDebugDialogsLogic.Follow(AHistoryMode, ASameWord, ANeedsQuery: Boolean): TAtlasDialogFollow;
begin
  Result := TAtlasDialogInput.Follow(AHistoryMode, ASameWord, ANeedsQuery);
end;

function TAtlasDebugDialogsLogic.WantsKey(const AInput: TAtlasDialogKeyInput): Boolean;
begin
  Result := TAtlasDialogInput.WantsKey(AInput);
end;

function TAtlasDebugDialogsLogic.Commit(const AText: string; ACaret, AWordStart: Integer; const AInsert: string;
  AHistoryMode: Boolean): TAtlasDialogCommit;
begin
  Result := TAtlasDialogInput.Commit(AText, ACaret, AWordStart, AInsert, AHistoryMode);
end;

function TAtlasDebugDialogsLogic.NewHistory(ALimit: Integer): IAtlasExpressionHistory;
begin
  Result := TAtlasExpressionHistory.Create(ALimit);
end;

function TAtlasDebugDialogsLogic.NewUserFile(const AFileName: string): IAtlasDebugUserFile;
begin
  Result := TAtlasDebugUserFile.Create(TAtlasDebugUserFile.UserFolder, AFileName);
end;

function TAtlasDebugDialogsLogic.NewStore(const AFileName, AWhat: string; ALimit: Integer): IAtlasExpressionStore;
begin
  Result := TAtlasExpressionStore.Create(NewUserFile(AFileName), AWhat, ALimit);
end;

end.
