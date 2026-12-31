/// <summary>Umbauten hinter IAtlasRefactoringCommands: Client-Befehle, Gliederung, „Sicher löschen“.</summary>
/// <remarks>
/// Umbauten hinter IAtlasRefactoringCommands: die Befehle der fehlenden Unit (#550) und der Projektwarnung (#531) sowie
/// die Umbaudialoge (Signatur ändern #100, Klasse verschieben #103, Überladung anlegen #674, Klasse herauslösen #2151,
/// out-Parameter zum Rückgabewert #2152, Typ ändern #2153 usw.), die den Server selbst fragen. TryRun holt die
/// Sitzung erst, wenn ein Befehl passt: Das kann den Server starten. Die Shell erzeugt die Instanz mit Diensten,
/// Sitzung, Meldungsansicht und Platzhalter-Modus. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Providers.Commands;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

type
  /// <summary>Was die Umbauten von der Shell brauchen.</summary>
  TAtlasRefactoringCommandsHost = record
    /// <summary>Fenster, Projekte, Editor und Code-Änderungen, die alle Umbauten gemeinsam nutzen.</summary>
    Services: TAtlasRefactoringServices;
    /// <summary>Laufende Sitzung (Server bei Bedarf gestartet) oder nil.</summary>
    Session: TFunc<TLspSession>;
    /// <summary>Zeile für die Meldungsansicht.</summary>
    Say: TProc<string>;
    /// <summary>Platzhalter-Modus nach „Überladung anlegen“; nil = nur der Cursor.</summary>
    Placeholders: TAtlasRefactoringPlaceholdersProc;
  end;

  /// <summary>Umbauten des Features über seine Abläufe.</summary>
  TAtlasRefactoringCommands = class(TInterfacedObject, IAtlasRefactoringCommands)
  private
    FHost: TAtlasRefactoringCommandsHost;
    /// <summary>„Überladung anlegen“ (#674), danach der Platzhalter-Modus.</summary>
    procedure RunOverloads(const AArgumentsJson: string);
    /// <summary>Umbaudialog zu ACommand; False ohne.</summary>
    function TryDialog(const ACommand, AArgumentsJson: string): Boolean;
    /// <summary>Befehl ohne Server zu ACommand; False ohne.</summary>
    function TryArguments(const ACommand, AArgumentsJson: string): Boolean;
  public
    /// <summary>AHost liefert Dienste, Sitzung, Meldungsansicht und Platzhalter-Modus.</summary>
    constructor Create(const AHost: TAtlasRefactoringCommandsHost);
    /// <inheritdoc/>
    function TryRun(const ACommand, AArgumentsJson: string): Boolean;
    /// <inheritdoc/>
    procedure RunSelected(const ACommand, AArgumentsJson: string; const ANames: TArray<string>);
    /// <inheritdoc/>
    procedure SafeDeleteAt(const AFileName: string; ALine, ACharacter: Integer);
    /// <inheritdoc/>
    function ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
      out AChosen: TArray<Boolean>): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Editor.Refactoring.Internals.AnonymousMethodAction,
  Atlas.IDE.Editor.Refactoring.Internals.ChangeSignatureAction,
  Atlas.IDE.Editor.Refactoring.Internals.ChangeTypeAction,
  Atlas.IDE.Editor.Refactoring.Internals.DisableWarningAction,
  Atlas.IDE.Editor.Refactoring.Internals.EnumTablesAction,
  Atlas.IDE.Editor.Refactoring.Internals.ExtractClassAction,
  Atlas.IDE.Editor.Refactoring.Internals.ExtractInterfaceAction,
  Atlas.IDE.Editor.Refactoring.Internals.ExtractSuperclassAction,
  Atlas.IDE.Editor.Refactoring.Internals.InlineAccessorAction,
  Atlas.IDE.Editor.Refactoring.Internals.InvertBooleanAction,
  Atlas.IDE.Editor.Refactoring.Internals.MethodKindAction,
  Atlas.IDE.Editor.Refactoring.Internals.MissingUnitAction,
  Atlas.IDE.Editor.Refactoring.Internals.MoveClassAction,
  Atlas.IDE.Editor.Refactoring.Internals.MoveMemberAction,
  Atlas.IDE.Editor.Refactoring.Internals.OutToResultAction,
  Atlas.IDE.Editor.Refactoring.Internals.OverloadsAction,
  Atlas.IDE.Editor.Refactoring.Internals.PromoteVariableAction,
  Atlas.IDE.Editor.Refactoring.Internals.PropertyFromAccessorsAction,
  Atlas.IDE.Editor.Refactoring.Internals.ReorderMemberAction,
  Atlas.IDE.Editor.Refactoring.Internals.SafeDelete,
  Atlas.IDE.Editor.Refactoring.Internals.SafeDeleteAction,
  Atlas.IDE.Editor.Refactoring.Internals.TypeAliasAction;

type
  /// <summary>Umbaudialog, der den Server selbst fragt (Signatur von Execute der Umbauten).</summary>
  TRefactoringRun = reference to procedure(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
    const AArgumentsJson: string; APolicy: TAtlasUnopenedPolicy; const AMessage: TProc<string>);

  /// <summary>Client-Befehl ohne Sitzung (Signatur der Befehle von fehlender Unit und Projektwarnung).</summary>
  TArgumentsRun = reference to procedure(const AServices: TAtlasRefactoringServices; const AArgumentsJson: string;
    const AMessage: TProc<string>);

  TRefactoring = record
    Command: string;
    Run: TRefactoringRun;
  end;

  TArgumentsCommand = record
    Command: string;
    Run: TArgumentsRun;
  end;

function Refactoring(const ACommand: string; const ARun: TRefactoringRun): TRefactoring;
begin
  Result.Command := ACommand;
  Result.Run := ARun;
end;

function ArgumentsCommand(const ACommand: string; const ARun: TArgumentsRun): TArgumentsCommand;
begin
  Result.Command := ACommand;
  Result.Run := ARun;
end;

/// <summary>Umbaudialoge, die den Server selbst fragen, je mit ihrem Befehl.</summary>
function Refactorings: TArray<TRefactoring>;
begin
  Result := [
    Refactoring(TAtlasIdeChangeSignature.cClientCommand, TAtlasIdeChangeSignature.Execute),
    Refactoring(TAtlasIdePropertyFromAccessors.cClientCommand, TAtlasIdePropertyFromAccessors.Execute),
    Refactoring(TAtlasIdeInlineAccessor.cClientCommand, TAtlasIdeInlineAccessor.Execute),
    Refactoring(TAtlasIdeSafeDelete.cClientCommand, TAtlasIdeSafeDelete.Execute),
    Refactoring(TAtlasIdeInvertBoolean.cClientCommand, TAtlasIdeInvertBoolean.Execute),
    Refactoring(TAtlasIdeDisableWarning.cClientCommand, TAtlasIdeDisableWarning.Execute),
    Refactoring(TAtlasIdePromoteVariable.cClientCommand, TAtlasIdePromoteVariable.Execute),
    Refactoring(TAtlasIdeAnonymousMethod.cClientCommand, TAtlasIdeAnonymousMethod.Execute),
    Refactoring(TAtlasIdeMethodKind.cClientCommand, TAtlasIdeMethodKind.Execute),
    Refactoring(TAtlasIdeTypeAlias.cClientCommand, TAtlasIdeTypeAlias.Execute),
    Refactoring(TAtlasIdeTypeAlias.cInlineClientCommand, TAtlasIdeTypeAlias.ExecuteInline),
    Refactoring(TAtlasIdeEnumTables.cClientCommand, TAtlasIdeEnumTables.Execute),
    Refactoring(TAtlasIdeEnumTables.cSyncClientCommand, TAtlasIdeEnumTables.ExecuteSync),
    Refactoring(TAtlasIdeExtractInterface.cClientCommand, TAtlasIdeExtractInterface.Execute),
    Refactoring(TAtlasIdeExtractSuperclass.cClientCommand, TAtlasIdeExtractSuperclass.Execute),
    Refactoring(TAtlasIdeMoveMember.cClientCommand, TAtlasIdeMoveMember.Execute),
    Refactoring(TAtlasIdeOutToResult.cClientCommand, TAtlasIdeOutToResult.Execute),
    Refactoring(TAtlasIdeChangeType.cClientCommand, TAtlasIdeChangeType.Execute),
    Refactoring(TAtlasIdeExtractClass.cClientCommand, TAtlasIdeExtractClass.Execute),
    Refactoring(TAtlasIdeMoveClass.cClientCommand, TAtlasIdeMoveClass.Execute)];
end;

/// <summary>Projektwarnung (#531) und fehlende Unit (#550), je mit ihrem Befehl.</summary>
function ArgumentsCommands: TArray<TArgumentsCommand>;
begin
  Result := [
    ArgumentsCommand(TAtlasIdeDisableWarning.cProjectCommand, TAtlasIdeDisableWarning.ExecuteProject),
    ArgumentsCommand(TAtlasIdeMissingUnit.cSearchPathCommand, TAtlasIdeMissingUnit.AddSearchPath),
    ArgumentsCommand(TAtlasIdeMissingUnit.cAddUnitCommand, TAtlasIdeMissingUnit.AddUnit),
    ArgumentsCommand(TAtlasIdeMissingUnit.cInfoCommand, TAtlasIdeMissingUnit.ShowInfo)];
end;

/// <summary>Einstellung für nicht geöffnete Dateien (editor.openForEdits).</summary>
function UnopenedPolicy: TAtlasUnopenedPolicy;
begin
  Result := TAtlasUnopenedPolicies.FromSetting(TAtlasEditorSettings.Current.OpenForEdits);
end;

{ TAtlasRefactoringCommands }

constructor TAtlasRefactoringCommands.Create(const AHost: TAtlasRefactoringCommandsHost);
begin
  inherited Create;
  FHost := AHost;
end;

procedure TAtlasRefactoringCommands.RunOverloads(const AArgumentsJson: string);
begin
  TAtlasIdeOverloads.Execute(FHost.Services, FHost.Session(), AArgumentsJson, UnopenedPolicy, FHost.Say,
    FHost.Placeholders);
end;

function TAtlasRefactoringCommands.TryDialog(const ACommand, AArgumentsJson: string): Boolean;
var
  mRefactoring: TRefactoring;
begin
  Result := False;
  for mRefactoring in Refactorings do
  begin
    if ACommand = mRefactoring.Command then
    begin
      mRefactoring.Run(FHost.Services, FHost.Session(), AArgumentsJson, UnopenedPolicy, FHost.Say);
      Exit(True);
    end;
  end;
end;

function TAtlasRefactoringCommands.TryArguments(const ACommand, AArgumentsJson: string): Boolean;
var
  mCommand: TArgumentsCommand;
begin
  Result := False;
  for mCommand in ArgumentsCommands do
  begin
    if ACommand = mCommand.Command then
    begin
      mCommand.Run(FHost.Services, AArgumentsJson, FHost.Say);
      Exit(True);
    end;
  end;
end;

function TAtlasRefactoringCommands.TryRun(const ACommand, AArgumentsJson: string): Boolean;
begin
  Result := ACommand = TAtlasIdeOverloads.cClientCommand;
  if Result then
  begin
    RunOverloads(AArgumentsJson);
  end
  else
  begin
    Result := TryDialog(ACommand, AArgumentsJson) or TryArguments(ACommand, AArgumentsJson);
  end;
end;

procedure TAtlasRefactoringCommands.RunSelected(const ACommand, AArgumentsJson: string;
  const ANames: TArray<string>);
var
  mSession: TLspSession;
  mPolicy: TAtlasUnopenedPolicy;
begin
  mSession := FHost.Session();
  mPolicy := UnopenedPolicy;
  if ACommand = TAtlasIdeMoveMember.cClientCommand then
  begin
    TAtlasIdeMoveMember.ExecuteWith(FHost.Services, mSession, AArgumentsJson, ANames, mPolicy, FHost.Say);
  end
  else if ACommand = TAtlasIdeExtractInterface.cClientCommand then
  begin
    TAtlasIdeExtractInterface.ExecuteWith(FHost.Services, mSession, AArgumentsJson, ANames, mPolicy, FHost.Say);
  end
  else if ACommand = TAtlasIdeExtractSuperclass.cClientCommand then
  begin
    TAtlasIdeExtractSuperclass.ExecuteWith(FHost.Services, mSession, AArgumentsJson, ANames, mPolicy, FHost.Say);
  end
  else if ACommand = TAtlasIdeSafeDelete.cClientCommand then
  begin
    // Die Argumente tragen schon alle gewählten Mitglieder.
    TAtlasIdeSafeDelete.Execute(FHost.Services, mSession, AArgumentsJson, mPolicy, FHost.Say);
  end
  else if ACommand = TAtlasIdeReorderMember.cCommand then
  begin
    TAtlasIdeReorderMember.Execute(FHost.Services, mSession, AArgumentsJson,
      TAtlasSettings.Current.MethodPlacement, mPolicy, FHost.Say);
  end;
end;

procedure TAtlasRefactoringCommands.SafeDeleteAt(const AFileName: string; ALine, ACharacter: Integer);
begin
  TAtlasIdeSafeDelete.Execute(FHost.Services, FHost.Session(),
    TAtlasSafeDelete.Arguments(TLspSession.PathToUri(AFileName), ALine, ACharacter), UnopenedPolicy, FHost.Say);
end;

function TAtlasRefactoringCommands.ChooseActions(const ATitle, AHint: string; const ATitles: TArray<string>;
  out AChosen: TArray<Boolean>): Boolean;
var
  mDialogs: IAtlasRefactoringDialogs;
begin
  AChosen := nil;
  mDialogs := FHost.Services.Dialogs;
  Result := (mDialogs <> nil) and mDialogs.ChooseActions(ATitle, AHint, ATitles, AChosen);
end;

end.
