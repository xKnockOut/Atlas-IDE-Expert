/// <summary>Gemeinsamer Stand der Editorbefehle: Sitzung, Meldungszeile und Ansicht.</summary>
/// <remarks>
/// Gemeinsamer Stand der Editorbefehle (#399), Vorfahr von TAtlasIdeEditorCommands
/// (Atlas.IDE.Editor.Shell.Commands.Editor, Beschreibung dort): Sitzung und Meldungszeile aus
/// Install, die von der Composition gesetzten Rückrufe und die obere Editoransicht
/// (Text an den Server abgleichen).</remarks>
unit Atlas.IDE.Editor.Shell.Commands.EditorContext;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.IDE.Editor.Refactoring.Contract.Commands;

type
  /// <summary>Platzhalter-Modus für eingesetzten Text (#88): ABefore = Puffertext vorher, AOffset = Anfang im
  /// Puffer.</summary>
  TAtlasPlaceholdersProc = reference to procedure(const AView: IOTAEditView; const ABefore: string;
    AOffset: Integer; const AExpansion: TAtlasSnippetExpansion);

  /// <summary>Stand und Hilfen der Editorbefehle.</summary>
  TAtlasEditorCommandContext = class
  protected const
    // Code-Aktionen und Befehle des Servers; Befehle können projektweit arbeiten.
    cCommandTimeoutMs = 30000;
  protected class var
    /// <summary>Sitzung, Meldungszeile und obere Ansicht aus Install.</summary>
    FView: TAtlasEditorCommandView;
    FOnPlaceholders: TAtlasPlaceholdersProc;
    FOnSignatureHelp: TProc;
    FOnUnitRelations: TProc;
    FOnSplitUnit: TProc;
  protected
    /// <summary>Laufende Sitzung des Servers; nil ohne.</summary>
    class function Session: TLspSession; static;
    /// <summary>AText als Zeile in die Meldungsansicht schreiben.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Umbauten mit Sitzung, Meldungszeile und Platzhalter-Modus der Editorbefehle.</summary>
    class function Refactorings: IAtlasRefactoringCommands; static;
    /// <summary>Oberste Editoransicht, ihr Text (an den Server abgeglichen) und die Auswahl als Bereich
    /// (leer am Cursor ohne Auswahl). False mit Meldung ohne Server oder Editor.</summary>
    class function Current(out AView: IOTAEditView; out AFileName: string; out ALines: TArray<string>;
      out ASelection: TLspRange): Boolean; static;
    /// <summary>Bereich eines Befunds (Zeilen des Prüfstands) auf den Text des Editors jetzt abbilden, weil die
    /// Marke mitwandert (#1818, #3745); False, wenn die Zeile gelöscht wurde.</summary>
    class function CurrentRange(const AFileName: string; const ARange: TLspRange;
      out ACurrent: TLspRange): Boolean; static;
  public
    /// <summary>Platzhalter-Modus nach „Überladung anlegen“; setzt die Composition, nil = ohne.</summary>
    class property OnPlaceholders: TAtlasPlaceholdersProc read FOnPlaceholders write FOnPlaceholders;
    /// <summary>Parameter-Hint an der Schreibmarke öffnen (atlas.showSignatureHelp, #1007); setzt die Composition,
    /// nil = nur der Sprung.</summary>
    class property OnSignatureHelp: TProc read FOnSignatureHelp write FOnSignatureHelp;
    /// <summary>Unit-Beziehungen der Unit im Editor zeigen (atlas.showUnitRelations, #896); setzt die
    /// Composition, nil = nichts.</summary>
    class property OnUnitRelations: TProc read FOnUnitRelations write FOnUnitRelations;
    /// <summary>Dialog „Unit aufteilen“ zeigen (atlas.splitUnit, #2154); setzt die Composition, nil = nichts.
    /// </summary>
    class property OnSplitUnit: TProc read FOnSplitUnit write FOnSplitUnit;
  end;

implementation

uses
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Editor.LineTracking,
  Atlas.ToolsApi.EditorLines.Tracker,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.Shell.Composition.Refactoring,
  Atlas.IDE.Editor.Refactoring.Providers.Commands,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

/// <summary>Platzhalter-Modus in der aktiven Ansicht, wenn sie die Datei zeigt (nach „Überladung anlegen“).</summary>
function PlaceholdersInFile(const APlaceholders: TAtlasPlaceholdersProc): TAtlasRefactoringPlaceholdersProc;
begin
  Result :=
    procedure(const AFileName, ABefore: string; AOffset: Integer; const AExpansion: TAtlasSnippetExpansion)
    var
      mView: IOTAEditView;
    begin
      mView := TAtlasEditorBuffer.ActiveView;
      if Assigned(APlaceholders) and TAtlasEditorBuffer.Shows(mView, AFileName) then
      begin
        APlaceholders(mView, ABefore, AOffset, AExpansion);
      end;
    end;
end;

{ TAtlasEditorCommandContext }

class function TAtlasEditorCommandContext.Session: TLspSession;
begin
  Result := FView.Session;
end;

class procedure TAtlasEditorCommandContext.Say(const AText: string);
begin
  FView.Say(AText);
end;

class function TAtlasEditorCommandContext.Refactorings: IAtlasRefactoringCommands;
var
  mHost: TAtlasRefactoringCommandsHost;
begin
  mHost := Default(TAtlasRefactoringCommandsHost);
  mHost.Services := EditorRefactoringServices;
  mHost.Session :=
    function: TLspSession
    begin
      Result := Session;
    end;
  mHost.Say :=
    procedure(AText: string)
    begin
      Say(AText);
    end;
  mHost.Placeholders := PlaceholdersInFile(FOnPlaceholders);
  Result := TAtlasRefactoringCommands.Create(mHost);
end;

class function TAtlasEditorCommandContext.CurrentRange(const AFileName: string; const ARange: TLspRange;
  out ACurrent: TLspRange): Boolean;
var
  mStore: IAtlasProblemStore;
  mLines: TAtlasTrackedLines;
  mStart, mEnd: Integer;
begin
  ACurrent := ARange;
  mLines := nil;
  if TAtlasEditorSettings.TrackLinesOn and
    TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasProblemStore, mStore) and mStore.Available then
  begin
    mLines := TAtlasIdeLineTracker.Current(AFileName, TAtlasLineTracking.cProblems, mStore.Stamp(AFileName));
  end;
  Result := TAtlasTrackedLines.Remap(mLines, ARange.StartPos.Line, ARange.EndPos.Line, mStart, mEnd);
  if Result then
  begin
    ACurrent := TLspRange.Create(mStart, ARange.StartPos.Character, mEnd, ARange.EndPos.Character);
  end;
end;

class function TAtlasEditorCommandContext.Current(out AView: IOTAEditView; out AFileName: string;
  out ALines: TArray<string>; out ASelection: TLspRange): Boolean;
begin
  Result := FView.Current(AView, AFileName, ALines, ASelection);
end;

end.
