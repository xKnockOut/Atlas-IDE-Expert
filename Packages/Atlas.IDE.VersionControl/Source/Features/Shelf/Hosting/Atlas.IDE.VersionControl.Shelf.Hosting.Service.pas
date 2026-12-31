/// <summary>Fenster „Atlas-Beiseitegelegt“ in der IDE: Blöcke ablegen, auflisten und wieder anwenden.</summary>
/// <remarks>
/// Fenster „Atlas-Beiseitegelegt“ (#898) in der IDE:
/// - Take legt einen Block ab, den die Änderungsmarken übergeben; ein offenes Fenster zeigt ihn sofort.
/// - ShowWindow liest die Ablage der geöffneten Projektgruppe und zeigt das Fenster.
/// - Die Befehle des Fensters führen die Abläufe aus Atlas.IDE.VersionControl.Shelf.Hosting.Flow aus, danach liest das
///   Fenster die Liste neu und zeigt den Hinweis in der Statuszeile.
/// - Wechselt das Projekt, zeigt ein offenes Fenster dessen Ablage (TAtlasIdeOpenWatch).
/// - Dienste reicht die Shell als TAtlasShelfServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.LineChanges.Shelf,
  Atlas.IDE.VersionControl.Shelf.Hosting.Flow;

type
  /// <summary>Ablage „Beiseitegelegt“ in der IDE: anmelden, ablegen, zeigen, abmelden.</summary>
  TAtlasIdeShelf = class
  private class var
    FState: TObject;
  public
    /// <summary>Meldet Fenster und Abläufe mit den Diensten AServices an.</summary>
    class procedure Install(const AServices: TAtlasShelfServices); static;
    /// <summary>Gibt Zustand und Fenster frei; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Uninstall; static;
    /// <summary>Ist die Ablage angemeldet?</summary>
    class function Installed: Boolean; static;
    /// <summary>Zeigt das Fenster mit der Ablage der geöffneten Projektgruppe; wirkungslos ohne Anmeldung.</summary>
    class procedure ShowWindow; static;
    /// <summary>Legt AHunk aus AFileName (Vergleichsbasis ABase) ab und setzt ihn danach mit ARevert zurück;
    /// wirkungslos ohne Anmeldung.</summary>
    class procedure Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
      const ARevert: TFunc<Boolean>); static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Hosting.Frame,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasShelf';

type
  /// <summary>Angemeldete Ablage mit ihrem Fenster.</summary>
  TShelfWindow = class
  private
    FFlow: TAtlasShelfFlow;
    FDock: TAtlasFrameDock;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch für den Wechsel des Projekts.</summary>
    FProjects: Integer;
    /// <summary>Lebender Frame oder nil.</summary>
    function Frame: TAtlasShelfFrame;
    /// <summary>Neuer Frame der IDE: Ereignis setzen und füllen.</summary>
    procedure Wire(AFrame: TAtlasShelfFrame);
    /// <summary>Liest die Ablage neu, wenn es das Fenster gibt.</summary>
    procedure Refresh;
    /// <summary>Führt AAction für AEntry aus und zeigt den Hinweis.</summary>
    procedure FrameAction(ASender: TObject; AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry);
    /// <summary>Führt AAction für AEntry aus; liefert den Hinweis für die Statuszeile.</summary>
    function Execute(AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry): string;
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    constructor Create(const AServices: TAtlasShelfServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster mit der jetzigen Ablage.</summary>
    procedure Show;
    /// <summary>Legt einen Block ab und zeigt ihn in einem offenen Fenster.</summary>
    procedure Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk; const ARevert: TFunc<Boolean>);
    /// <summary>Wendet das IDE-Thema an.</summary>
    procedure ApplyTheme;
  end;

{ TShelfWindow }

constructor TShelfWindow.Create(const AServices: TAtlasShelfServices);
begin
  inherited Create;
  FFlow := TAtlasShelfFlow.Create(AServices);
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasShelfTexts.Text(TAtlasShelfTextId.Caption);
    end, TAtlasShelfFrame,
    procedure(AFrame: TCustomFrame)
    begin
      Wire(TAtlasShelfFrame(AFrame));
    end);
  FProjects := TAtlasIdeOpenWatch.RegisterProjects(Refresh);
end;

destructor TShelfWindow.Destroy;
var
  mFrame: TAtlasShelfFrame;
begin
  TAtlasIdeOpenWatch.Unregister(FProjects);
  // Den Frame kann die IDE länger halten.
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnAction := nil;
  end;
  FDock.Free;
  FFlow.Free;
  inherited Destroy;
end;

function TShelfWindow.Frame: TAtlasShelfFrame;
begin
  Result := TAtlasShelfFrame(FDock.Frame);
end;

procedure TShelfWindow.Wire(AFrame: TAtlasShelfFrame);
var
  mContent: TAtlasShelfContent;
begin
  AFrame.OnAction := FrameAction;
  mContent.Group := FFlow.Services.Group();
  mContent.Entries := FFlow.Services.Store.Entries;
  mContent.CanUndo := FFlow.Services.Store.CanUndo;
  mContent.BaseText := FFlow.Services.BaseText;
  AFrame.SetContent(mContent);
end;

procedure TShelfWindow.Refresh;
begin
  if Frame <> nil then
  begin
    Wire(Frame);
  end;
end;

procedure TShelfWindow.Show;
begin
  FDock.Show;
  Refresh;
end;

procedure TShelfWindow.Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
  const ARevert: TFunc<Boolean>);
begin
  FFlow.Take(AFileName, ABase, AHunk, ARevert, Refresh);
end;

function TShelfWindow.Execute(AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry): string;
begin
  Result := '';
  case AAction of
    TAtlasShelfAction.Apply:
      Result := FFlow.Apply(AEntry);
    TAtlasShelfAction.ShowPlace:
      Result := FFlow.ShowPlace(AEntry);
    TAtlasShelfAction.Rename:
      Result := FFlow.Rename(AEntry);
    TAtlasShelfAction.Discard:
      Result := FFlow.Discard(AEntry);
    TAtlasShelfAction.Undo:
      Result := FFlow.Undo;
    TAtlasShelfAction.Refresh:
      Result := '';
  end;
end;

procedure TShelfWindow.FrameAction(ASender: TObject; AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry);
var
  mNotice: string;
begin
  mNotice := Execute(AAction, AEntry);
  // Ein Dialog dazwischen kann das Fenster geschlossen haben.
  Refresh;
  if Frame <> nil then
  begin
    Frame.ShowNotice(mNotice);
  end;
end;

procedure TShelfWindow.ApplyTheme;
begin
  FDock.ApplyTheme;
end;

{ TAtlasIdeShelf }

class procedure TAtlasIdeShelf.Install(const AServices: TAtlasShelfServices);
begin
  FreeAndNil(FState);
  FState := TShelfWindow.Create(AServices);
end;

class procedure TAtlasIdeShelf.Uninstall;
begin
  FreeAndNil(FState);
end;

class function TAtlasIdeShelf.Installed: Boolean;
begin
  Result := FState <> nil;
end;

class procedure TAtlasIdeShelf.ShowWindow;
begin
  if FState <> nil then
  begin
    TShelfWindow(FState).Show;
  end;
end;

class procedure TAtlasIdeShelf.Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
  const ARevert: TFunc<Boolean>);
begin
  if FState <> nil then
  begin
    TShelfWindow(FState).Take(AFileName, ABase, AHunk, ARevert);
  end;
end;

class procedure TAtlasIdeShelf.ThemeChanged;
begin
  if FState <> nil then
  begin
    TShelfWindow(FState).ApplyTheme;
  end;
end;

end.
