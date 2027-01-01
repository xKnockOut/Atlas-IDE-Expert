/// <summary>Sprünge im Editor: Typdefinition, Deklaration ⇄ Implementierung, Gegenstück, nächster Befund.</summary>
/// <remarks>
/// - Gehe zu Typdefinition (#399, textDocument/typeDefinition).
/// - Zwischen Deklaration und Implementierung wechseln (#775): ohne Server, direkt aus dem Puffer
///   (Atlas.Text.PascalScan.MethodToggle).
/// - Sprung zum Gegenstück (#635), ohne Server.
/// - Nächster bzw. vorheriger Befund in der oberen Datei (#509): alle Atlas-Diagnosen der Datei aus dem
///   Problemspeicher, am Ende wieder von vorn; ohne Server. Ist das Fenster „Atlas-Prüfung“ sichtbar, geht es durch
///   dessen gefilterte Liste (#909), auch in andere Dateien.
/// Meldungen nur als Zeile in der Meldungsansicht, nie als Dialog. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Navigation.Hosting.Commands;

interface

uses
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Editor.Navigation.Contract;

type
  /// <summary>Sprünge im oberen Editor.</summary>
  TAtlasIdeNavigationCommands = class
  private
    FServices: TAtlasNavigationServices;
    FView: TAtlasEditorCommandView;
  public
    /// <summary>AServices: Rechnung und Befunde; AView: Sitzung, Meldungszeile und obere Ansicht.</summary>
    constructor Create(const AServices: TAtlasNavigationServices; const AView: TAtlasEditorCommandView);
    /// <summary>Zur Definition des Typs am Cursor springen.</summary>
    procedure GoToTypeDefinition;
    /// <summary>Cursor zum Gegenstück der Methode am Cursor (Deklaration ⇄ Implementierung, #775); False ohne
    /// Gegenstück, dann ohne Meldung (die Taste geht an die IDE weiter).</summary>
    class function TryToggleMethod: Boolean; static;
    /// <summary>Wie TryToggleMethod, für Menü und Palette: ohne Gegenstück eine Zeile in der Meldungsansicht.</summary>
    procedure ToggleMethod;
    /// <summary>Sprung zum Gegenstück (#635) reihum; mit ASelect vom Cursor bis zum Gegenstück markieren. Ohne
    /// eindeutiges Gegenstück passiert nichts.</summary>
    procedure JumpToMatch(ASelect: Boolean);
    /// <summary>Cursor zum nächsten (AForward) bzw. vorherigen Befund der oberen Datei (#509); ohne Befund eine
    /// Zeile in der Meldungsansicht.</summary>
    procedure StepProblem(AForward: Boolean);
  end;

implementation

uses
  ToolsAPI,
  System.SysUtils,
  Atlas.Text.Defines,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.Plugin.Build.Target,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.InlineHints,
  Atlas.ToolsApi.Build.Target,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Navigation.Hosting.Texts;

/// <summary>Symbole der bedingten Übersetzung des aktiven Projekts (Plattform und DCC_Define), damit der
/// Methodenwechsel dieselben $IFDEF-Zweige sieht wie der Compiler; nil ohne Projekt (dann Delphi für Win32).</summary>
function ProjectDefines: TArray<string>;
var
  mTarget: TAtlasBuildTarget;
begin
  Result := nil;
  if TAtlasIdeBuildTarget.Read(mTarget) then
  begin
    Result := TTextDefines.Predefined(mTarget.Platform, CompilerVersion) + mTarget.Defines;
  end;
end;

{ TAtlasIdeNavigationCommands }

constructor TAtlasIdeNavigationCommands.Create(const AServices: TAtlasNavigationServices;
  const AView: TAtlasEditorCommandView);
begin
  inherited Create;
  FServices := AServices;
  FView := AView;
end;

procedure TAtlasIdeNavigationCommands.GoToTypeDefinition;
var
  mView: IOTAEditView;
  mFileName: string;
  mLines: TArray<string>;
  mSelection: TLspRange;
  mFound: TArray<TLspLocation>;
begin
  if not FView.Current(mView, mFileName, mLines, mSelection) then
  begin
    Exit;
  end;
  try
    mFound := FView.Session.TypeDefinition(mFileName, mSelection.StartPos.Line, mSelection.StartPos.Character);
  except
    on E: ELspClientError do
    begin
      FView.Say(TAtlasStrings.Fmt(TAtlasTextId.EditorFailed, [E.Message]));
      Exit;
    end;
  end;
  if Length(mFound) = 0 then
  begin
    FView.Say(TAtlasStrings.Text(TAtlasTextId.ResultsNothing));
    Exit;
  end;
  // Ein Typ hat eine Deklaration; bei mehreren (Forward-Deklaration) die erste.
  TAtlasIdeNavigation.GoToLocation(mFound[0].FileName, mFound[0].Line, mFound[0].Character);
end;

class function TAtlasIdeNavigationCommands.TryToggleMethod: Boolean;
var
  mCaret: TAtlasEditorCaret;
  mTarget: TAtlasMethodPlace;
begin
  Result := TAtlasEditorCommandView.Caret(mCaret) and TAtlasMethodToggle.Counterpart(mCaret.Text, mCaret.Row,
    mCaret.Character, mTarget, ProjectDefines);
  if Result then
  begin
    TAtlasEditorCommandView.MoveCaret(mCaret, TLspTextPosition.Create(mTarget.Line, mTarget.Character));
  end;
end;

procedure TAtlasIdeNavigationCommands.ToggleMethod;
begin
  if not TryToggleMethod then
  begin
    FView.Say(TAtlasNavigationTexts.Text(TAtlasNavigationTextId.MethodToggleNone));
  end;
end;

procedure TAtlasIdeNavigationCommands.JumpToMatch(ASelect: Boolean);
var
  mCaret: TAtlasEditorCaret;
  mTarget: TLspTextPosition;
  mRange: TLspRange;
begin
  if not TAtlasEditorSettings.Current.JumpToMatch or not TAtlasEditorCommandView.Caret(mCaret) then
  begin
    Exit;
  end;
  if ASelect then
  begin
    if FServices.MatchJump.Selection(mCaret.Text, mCaret.Row, mCaret.Character, mRange) then
    begin
      TAtlasEditorCommandView.Select(mCaret.View, mCaret.Lines, mRange);
    end;
  end
  else if FServices.MatchJump.Target(mCaret.Text, mCaret.Row, mCaret.Character, mTarget) then
  begin
    TAtlasEditorCommandView.MoveCaret(mCaret, mTarget);
  end;
end;

procedure TAtlasIdeNavigationCommands.StepProblem(AForward: Boolean);
var
  mCaret: TAtlasEditorCaret;
  mProblems: TArray<TAtlasProblem>;
  mTarget: TAtlasProblem;
begin
  if not TAtlasEditorCommandView.Caret(mCaret) then
  begin
    Exit;
  end;
  if Assigned(FServices.StepWindow) and FServices.StepWindow(AForward) then
  begin
    Exit;
  end;
  mProblems := nil;
  if (FServices.Problems <> nil) and TAtlasEditorSettings.ProblemMarksOn then
  begin
    mProblems := FServices.Problems.ForFile(mCaret.View.Buffer.FileName);
  end;
  if not TAtlasInlineDiagnostics.Next(mProblems, mCaret.Row, mCaret.Character, AForward, mTarget) then
  begin
    FView.Say(TAtlasNavigationTexts.Text(TAtlasNavigationTextId.ProblemNoneInFile));
    Exit;
  end;
  TAtlasEditorCommandView.MoveCaret(mCaret, TLspTextPosition.Create(mTarget.StartLine, mTarget.StartCharacter));
end;

end.
