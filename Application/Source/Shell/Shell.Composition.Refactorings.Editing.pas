/// <summary>Dienste der Refactoring-Befehle aus Editing, zusammengestellt aus denen der Shell.</summary>
/// <remarks>Was Editing aus anderen Features braucht, kommt hier dazu: Code-Aktionen zu Namenstabellen und fehlenden
/// Units aus Lsp, Datenfluss und Prüfung für „Typ ändern“ (Shell.Composition.Refactorings.Types).</remarks>
unit Shell.Composition.Refactorings.Editing;

interface

uses
  Editing.Adapters.RefactoringCommands,
  Lsp.Adapters.EnumTableCommands,
  Shell.Composition.Refactorings.Services;

/// <summary>Dienste für Editing aus AServices; die Code-Aktionen von AEnumTables stehen zwischen denen von Editing.
/// </summary>
function EditingServicesOf(const AServices: TShellRefactoringServices;
  AEnumTables: TLspEnumTableCommands): TEditingCommandServices;

implementation

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Editor,
  Lsp.Providers.MissingUnitActions,
  Shell.Composition.Refactorings.Types;

/// <summary>Code-Aktionen von ATables; die Methodenreferenz hält das Objekt über seine Schnittstelle.</summary>
function EnumTableActions(ATables: TLspEnumTableCommands): TEditingActionsFunc;
var
  mHold: IServerCommandFeature;
begin
  mHold := ATables;
  Result :=
    function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>
    begin
      Result := nil;
      if mHold <> nil then
      begin
        Result := ATables.Actions(AUri, ARange);
      end;
    end;
end;

/// <summary>Code-Aktionen „Unit nicht gefunden“ (#550) mit den Diensten AServices.</summary>
function MissingUnitActions(const AServices: TShellRefactoringServices): TEditingActionsFunc;
var
  mActions: ILspExtraActions;
begin
  mActions := TLspMissingUnitActions.Create(AServices.SettingsFor, AServices.MessagesFor,
    AServices.MissingUnitSetupFor);
  Result :=
    function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>
    begin
      Result := mActions.Actions(AUri, ARange);
    end;
end;

function EditingServicesOf(const AServices: TShellRefactoringServices;
  AEnumTables: TLspEnumTableCommands): TEditingCommandServices;
begin
  Result := Default(TEditingCommandServices);
  Result.Base := BaseServices(AServices);
  Result.ProjectFiles := AServices.ProjectFiles;
  Result.CompanionFilesFor := AServices.CompanionFilesFor;
  Result.SettingsFor := AServices.SettingsFor;
  Result.FormatStyleFor := AServices.FormatStyleFor;
  Result.LanguageLevelFor := AServices.LanguageLevelFor;
  Result.DelphiVersionFor := AServices.DelphiVersionFor;
  Result.UsesContextFor := AServices.UsesContextFor;
  Result.MessagesFor := AServices.MessagesFor;
  Result.NewNamesFor := AServices.NewNamesFor;
  Result.NamingFor := AServices.NamingFor;
  Result.TypeCommentFor := AServices.TypeCommentFor;
  Result.EnumTableActions := EnumTableActions(AEnumTables);
  Result.MissingUnitActions := MissingUnitActions(AServices);
  Result.ChangeTypeFlow := TShellChangeType.Flow(AServices);
  Result.ChangeTypeCheck := TShellChangeType.Check(AServices);
end;

end.
