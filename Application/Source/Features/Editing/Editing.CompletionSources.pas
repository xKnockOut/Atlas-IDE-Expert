/// <summary>Beiträge von Editing zur Vervollständigung im Editor.</summary>
/// <remarks>Schnellbefehle nach „/“, Methode aus Aufruf, Zugriffe einer Property, Code-Vorlagen und unbekannte Namen
/// deklarieren (Editing.Internals.Completion.*) als Quellen für TCompletionSources, dazu die Änderungen von „with
/// auflösen“. Die Unit liegt im Root des Features: Quellen arbeiten mit Baum und Namensauflösung (TCompletionRequest),
/// ein Contract kann sie deshalb nicht beschreiben. Nach außen geht nur Editing.Composition.Completion.</remarks>
unit Editing.CompletionSources;

interface

uses
  Atlas.Common.Completion.Answer,
  Atlas.Common.Completion.Request,
  Atlas.Common.Documents.Contract,
  Editing.Contract,
  Editing.Contract.CommandServices;

type
  /// <summary>Änderungen für „with auflösen“ zu ARequest in AEdits; False ohne.</summary>
  TEditingWithEditsFunc = reference to function(ARequest: TCompletionRequest;
    out AEdits: TArray<TTextEdit>): Boolean;

  /// <summary>Quellen der Vervollständigung mit den Diensten der Refactorings.</summary>
  TEditingCompletionSources = record
    /// <summary>Meldet alle Quellen bei ASources an.</summary>
    class procedure AddTo(ASources: TCompletionSources; const AServices: TEditingCommandServices;
      const ASlash: TSlashCompletionServices); static;
    /// <summary>„with auflösen“, abschaltbar mit refactoring.resolveWith (#50).</summary>
    class function WithEdits(const AServices: TEditingCommandServices): TEditingWithEditsFunc; static;
  end;

implementation

uses
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Completion.Contract,
  Editing.Internals.CommandParts,
  Editing.Internals.Completion.ContextSnippets,
  Editing.Internals.Completion.CreateMethod,
  Editing.Internals.Completion.Declare,
  Editing.Internals.Completion.Properties,
  Editing.Internals.Completion.Slash,
  Editing.Internals.Refactorings;

/// <summary>„Methode anlegen“ zu einer Anfrage mit Titel und Detail, abschaltbar mit refactoring.createMethod.</summary>
function MethodCreator(const AServices: TEditingCommandServices): TEditingCreateMethodFunc;
var
  mServices: TEditingCommandServices;
begin
  mServices := AServices;
  Result :=
    function(ARequest: TCompletionRequest; out ATitle, ADetail: string; out AEdits: TArray<TTextEdit>): Boolean
    var
      mContext: TRefactoringContext;
      mCreated: TCreatedMethod;
    begin
      ATitle := '';
      ADetail := '';
      AEdits := nil;
      mContext := RefactoringContext(mServices, ARequest.Uri);
      // Nur Änderungen in dieser Datei; die Klasse in einer anderen Unit bekommt die Code-Aktion.
      Result := mContext.Settings.CreateMethod and TEditingRefactorings.CreateMethod(ARequest.Resolver, ARequest.Tree,
        ARequest.Text, ARequest.Position, mContext, mCreated) and (mCreated.FileEdits = nil);
      if Result then
      begin
        ATitle := mCreated.Title;
        ADetail := mCreated.Detail;
        AEdits := mCreated.Edits;
      end;
    end;
end;

{ TEditingCompletionSources }

class procedure TEditingCompletionSources.AddTo(ASources: TCompletionSources;
  const AServices: TEditingCommandServices; const ASlash: TSlashCompletionServices);
begin
  // Schnellbefehle nach "/" (#293) samt Argumenten; /ignore mit den Regeln der Zeile darunter (#297).
  ASources.Add(TCompletionSlot.Slash, TEditingSlashCompletion.Source(ASlash.CommandsFor, ASlash.RuleIdsAt,
    ASlash.CatalogIds));
  // Methode aus Aufruf anlegen nach "(" bzw. mit Strg+Leer (#472).
  ASources.Add(TCompletionSlot.CreateMethod, TEditingCreateMethodCompletion.Source(MethodCreator(AServices)));
  // Zugriffe in "property … read/write" samt Anlegen (#31, #467) allein in der property-Zeile.
  ASources.Add(TCompletionSlot.PropertyAccess, TEditingPropertyCompletion.Source());
  // Code-Vorlagen am Zeilenanfang (#51) am Ende der Liste.
  ASources.Add(TCompletionSlot.ContextSnippets, TEditingContextSnippetCompletion.Source());
  // Unbekannte Namen deklarieren (#471) ganz am Ende.
  ASources.Add(TCompletionSlot.Declare, TEditingDeclareCompletion.Source());
end;

class function TEditingCompletionSources.WithEdits(const AServices: TEditingCommandServices): TEditingWithEditsFunc;
var
  mServices: TEditingCommandServices;
begin
  mServices := AServices;
  Result :=
    function(ARequest: TCompletionRequest; out AEdits: TArray<TTextEdit>): Boolean
    var
      mContext: TRefactoringContext;
      mAction: TCodeAction;
    begin
      AEdits := nil;
      mContext := RefactoringContext(mServices, ARequest.Uri);
      mContext.CaretMarker := True;
      Result := mContext.Settings.ResolveWith and TEditingRefactorings.WithAction(ARequest.Resolver, ARequest.Tree,
        ARequest.Text, ARequest.Position, mContext, mAction);
      if Result then
      begin
        AEdits := mAction.Edits;
      end;
    end;
end;

end.
