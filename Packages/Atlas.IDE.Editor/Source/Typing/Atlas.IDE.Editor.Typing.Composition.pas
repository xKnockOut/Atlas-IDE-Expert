unit Atlas.IDE.Editor.Typing.Composition;

// Setzt die Befehle des Features der Tipphilfen aus dem Hosting zusammen (TAtlasTypingActions); die Composition des
// Moduls reicht sie beim Start an TAtlasEditorFeatureActions und leert sie beim Stop.

interface

uses
  Atlas.IDE.Editor.Typing.Contract.Actions;

type
  TAtlasTypingComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasTypingActions; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Editor.Typing.Contract.NewLine,
  Atlas.IDE.Editor.Typing.Hosting.EnterWatch,
  Atlas.IDE.Editor.Typing.Hosting.PatternContinuation,
  Atlas.IDE.Editor.Typing.Hosting.Ghost,
  Atlas.IDE.Editor.Typing.Hosting.SmartIndent,
  Atlas.IDE.Editor.Typing.Hosting.SmartPaste,
  Atlas.IDE.Editor.Typing.Hosting.BlockComment,
  Atlas.IDE.Editor.Typing.Hosting.StatementCompletion,
  Atlas.IDE.Editor.Typing.Hosting.NewLine,
  Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions;

{ TAtlasTypingComposition }

class function TAtlasTypingComposition.Actions: TAtlasTypingActions;
begin
  Result := Default(TAtlasTypingActions);
  Result.PatternDismiss :=
    procedure
    begin
      TAtlasIdePatternContinuation.Dismiss;
    end;
  Result.GhostDismiss :=
    procedure
    begin
      TAtlasIdeGhostSuggestions.Dismiss;
    end;
  Result.SmartPasteDismiss :=
    procedure
    begin
      TAtlasIdeSmartPaste.Dismiss;
    end;
  Result.PatternModified :=
    procedure
    begin
      TAtlasIdePatternContinuation.EditorModified;
    end;
  Result.EnterModified :=
    procedure(const AView: IInterface)
    var
      mView: IOTAEditView;
    begin
      if Supports(AView, IOTAEditView, mView) then
      begin
        TAtlasEnterWatch.EditorModified(mView);
      end;
    end;
  Result.SmartIndentModified :=
    procedure(const AView: IInterface)
    var
      mView: IOTAEditView;
    begin
      if Supports(AView, IOTAEditView, mView) then
      begin
        TAtlasIdeSmartIndent.EditorModified(mView);
      end;
    end;
  Result.GhostModified :=
    procedure
    begin
      TAtlasIdeGhostSuggestions.EditorModified;
    end;
  Result.SmartPasteModified :=
    procedure
    begin
      TAtlasIdeSmartPaste.EditorModified;
    end;
  Result.ToggleBlockComment :=
    procedure
    begin
      TAtlasIdeBlockComment.Run;
    end;
  Result.CompleteStatement :=
    procedure
    begin
      TAtlasIdeStatementCompletion.Run;
    end;
  Result.NewLine :=
    procedure(ADirection: TAtlasNewLineDirection)
    begin
      TAtlasIdeNewLine.Run(ADirection);
    end;
  Result.LearnedEnabled :=
    function: Boolean
    begin
      Result := TAtlasIdeLearnedSuggestions.Enabled;
    end;
  Result.ShowLearned :=
    procedure
    begin
      TAtlasIdeLearnedSuggestions.ShowPatterns;
    end;
end;

end.
