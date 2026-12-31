/// <summary>Öffnet ein Formular mit Merge-Konflikt als Text, sobald die IDE seine Unit öffnet.</summary>
/// <remarks>
/// Formulare mit Merge-Konflikt (#1892): Eine .dfm mit Marken kann der Designer nicht laden. Öffnet die IDE eine Unit,
/// deren .dfm bzw. .fmx noch Konfliktblöcke enthält, zeigt Atlas das Formular danach als Text am ersten Block, mit
/// denselben Farben und Knöpfen wie eine Unit. Nach dem Auflösen lädt der Designer wieder (Alt+F12). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Forms;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Services;

type
  /// <summary>Öffnet Formulare mit Konflikt als Text am ersten Block.</summary>
  TAtlasIdeConflictForms = class
  private
    /// <summary>Dienste des Features.</summary>
    FServices: TAtlasConflictServices;
    /// <summary>Beendet die Beobachtung; nil ohne.</summary>
    FUnwatch: TProc;
    /// <summary>Die IDE hat AFileName geöffnet.</summary>
    procedure Opened(AFileName: string);
    /// <summary>Formular AForm der geöffneten Datei AOpened als Text am ersten Block zeigen, nach dem laufenden
    /// Ereignis der IDE; nicht, wenn dann eine andere Datei vorn ist (Projekt mit mehreren Dateien geladen).</summary>
    procedure ShowAsText(const AOpened: string; const AForm: TAtlasConflictFile);
  public
    /// <summary>Beobachtet ab sofort die geöffneten Dateien.</summary>
    constructor Create(const AServices: TAtlasConflictServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Zeigt AFileName am Block ab ALine (0-basiert); ein Formular als Text, denn der Designer scheitert an
    /// den Marken. False, wenn die IDE das Formular nicht als Text öffnet, und für eine Projektdatei (.dproj,
    /// .groupproj), für die sie den Projektquelltext zeigte; die Meldung dazu geht an AMessage.</summary>
    class function GoToBlock(const AFileName: string; ALine: Integer; const AMessage: TProc<string>): Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

{ TAtlasIdeConflictForms }

constructor TAtlasIdeConflictForms.Create(const AServices: TAtlasConflictServices);
begin
  inherited Create;
  FServices := AServices;
  FUnwatch := FServices.WatchFiles(Opened, nil);
end;

destructor TAtlasIdeConflictForms.Destroy;
begin
  if Assigned(FUnwatch) then
  begin
    FUnwatch();
  end;
  inherited Destroy;
end;

procedure TAtlasIdeConflictForms.Opened(AFileName: string);
var
  mForms: TArray<TAtlasConflictFile>;
begin
  mForms := FServices.Scan.Find(FServices.Plan.FormsOf(AFileName), nil);
  // Hat die Unit selbst Konflikte, bleibt sie vorn: Der Benutzer oder ein Sprung wollte dorthin, das Formular kommt mit
  // „Nächster Merge-Konflikt“.
  if (mForms <> nil) and (FServices.Scan.Find([AFileName], nil) = nil) then
  begin
    ShowAsText(AFileName, mForms[0]);
  end;
end;

/// <summary>Ist AFileName vorn im Editor? Auch True, solange keine Datei vorn ist.</summary>
function IsInFront(const AFileName: string): Boolean;
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView = nil) or (mView.Buffer = nil) or TPathKeys.Same(mView.Buffer.FileName, AFileName);
end;

procedure TAtlasIdeConflictForms.ShowAsText(const AOpened: string; const AForm: TAtlasConflictFile);
var
  mOpened: string;
  mForm: TAtlasConflictFile;
  mMessage: TProc<string>;
begin
  mOpened := AOpened;
  mForm := AForm;
  mMessage := FServices.Message;
  // Erst nach dem Öffnen der Unit: Die IDE ist noch mitten darin.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Conflicts,
    procedure
    begin
      if IsInFront(mOpened) and GoToBlock(mForm.FileName, mForm.Lines[0], mMessage) then
      begin
        mMessage(TAtlasConflictTexts.Fmt(TAtlasConflictTextId.FormAsText, [ExtractFileName(mForm.FileName)]));
      end;
    end);
end;

class function TAtlasIdeConflictForms.GoToBlock(const AFileName: string; ALine: Integer;
  const AMessage: TProc<string>): Boolean;
begin
  Result := not TAtlasIdeFiles.IsProjectFile(AFileName);
  if not Result then
  begin
    AMessage(TAtlasConflictTexts.Fmt(TAtlasConflictTextId.ProjectFile, [ExtractFileName(AFileName), ALine + 1]));
    Exit;
  end;
  if not TAtlasIdeFiles.IsFormFile(AFileName) then
  begin
    TAtlasIdeNavigation.GoToLocation(AFileName, ALine, 0);
    Exit;
  end;
  Result := TAtlasIdeNavigation.ShowFormText(AFileName, ALine);
  if not Result then
  begin
    AMessage(TAtlasConflictTexts.Fmt(TAtlasConflictTextId.FormNotText, [ExtractFileName(AFileName)]));
  end;
end;

end.
