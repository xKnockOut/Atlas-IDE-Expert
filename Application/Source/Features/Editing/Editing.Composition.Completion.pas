/// <summary>Meldet die Beiträge von Editing zur Vervollständigung an.</summary>
unit Editing.Composition.Completion;

interface

uses
  Atlas.Common.Completion.Answer,
  Editing.Adapters.RefactoringCommands,
  Editing.CompletionSources,
  Editing.Contract;

type
  TEditingWithEditsFunc = Editing.CompletionSources.TEditingWithEditsFunc;

  TEditingCompletionComposition = record
    /// <summary>Meldet die Quellen mit den Diensten AServices der Refactorings bei ASources an.</summary>
    class procedure AddSources(ASources: TCompletionSources; const AServices: TEditingCommandServices;
      const ASlash: TSlashCompletionServices); static;
    /// <summary>Änderungen für „with auflösen“ mit den Diensten AServices.</summary>
    class function WithEdits(const AServices: TEditingCommandServices): TEditingWithEditsFunc; static;
  end;

implementation

{ TEditingCompletionComposition }

class procedure TEditingCompletionComposition.AddSources(ASources: TCompletionSources;
  const AServices: TEditingCommandServices; const ASlash: TSlashCompletionServices);
begin
  TEditingCompletionSources.AddTo(ASources, AServices, ASlash);
end;

class function TEditingCompletionComposition.WithEdits(const AServices: TEditingCommandServices): TEditingWithEditsFunc;
begin
  Result := TEditingCompletionSources.WithEdits(AServices);
end;

end.
