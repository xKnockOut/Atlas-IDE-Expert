/// <summary>Fenster „Atlas-Beiseitegelegt“ in der IDE: Blöcke ablegen, auflisten und wieder anwenden.</summary>
/// <remarks>
/// Fenster „Atlas-Beiseitegelegt“ (#898) in der IDE:
/// - Take legt einen Block ab, den die Änderungsmarken übergeben; ein offenes Fenster zeigt ihn sofort.
/// - ShowWindow liest die Ablage der geöffneten Projektgruppe und zeigt das Fenster.
/// - Die Befehle des Fensters führen die Abläufe des Features (IAtlasShelfFlow) aus, danach liest das Fenster die
///   Liste neu und zeigt den Hinweis in der Statuszeile.
/// - Wechselt das Projekt, zeigt ein offenes Fenster dessen Ablage (TAtlasIdeOpenWatch).
/// - Ablauf und Ablage reicht die Shell als TAtlasShelfWindowServices herein und nimmt sie beim Abmelden zurück
///   (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow;

type
  /// <summary>Was das Fenster von außen braucht.</summary>
  TAtlasShelfWindowServices = record
    /// <summary>Abläufe des Beiseitelegens.</summary>
    Flow: IAtlasShelfFlow;
    /// <summary>Ablage der geöffneten Projektgruppe.</summary>
    Store: IAtlasShelfStore;
    /// <summary>Datei der geöffneten Projektgruppe; '' ohne.</summary>
    Group: TFunc<string>;
    /// <summary>Vergleichsbasis in Worten.</summary>
    BaseText: TFunc<string, string>;
  end;

  /// <summary>Ablage „Beiseitegelegt“ in der IDE: anmelden, ablegen, zeigen, abmelden.</summary>
  TAtlasIdeShelf = class
  private class var
    FState: TObject;
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    class procedure Install(const AServices: TAtlasShelfWindowServices); static;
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
  Atlas.IDE.VersionControl.Shelf.Hosting.Frame,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts,
  Atlas.IDE.VersionControl.Shelf.Hosting.View;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasShelf';

type
  /// <summary>Angemeldete Ablage mit ihrem Fenster.</summary>
  TShelfWindow = class
  private
    FServices: TAtlasShelfWindowServices;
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
    /// <summary>Führt AAction für AEntry aus; liefert den Hinweis für die Statuszeile; Refresh hat keinen.</summary>
    function Execute(AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    constructor Create(const AServices: TAtlasShelfWindowServices);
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

constructor TShelfWindow.Create(const AServices: TAtlasShelfWindowServices);
begin
  inherited Create;
  FServices := AServices;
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
  mContent.Group := FServices.Group();
  mContent.Entries := FServices.Store.Entries;
  mContent.CanUndo := FServices.Store.CanUndo;
  mContent.BaseText := FServices.BaseText;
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
  FServices.Flow.Take(AFileName, ABase, AHunk, ARevert, Refresh);
end;

function TShelfWindow.Execute(AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
begin
  case AAction of
    TAtlasShelfAction.Apply:
      Result := FServices.Flow.Apply(AEntry);
    TAtlasShelfAction.ShowPlace:
      Result := FServices.Flow.ShowPlace(AEntry);
    TAtlasShelfAction.Rename:
      Result := FServices.Flow.Rename(AEntry);
    TAtlasShelfAction.Discard:
      Result := FServices.Flow.Discard(AEntry);
    TAtlasShelfAction.Undo:
      Result := FServices.Flow.Undo;
  else
    // Refresh: nur neu lesen, kein Hinweis.
    Result := Default(TAtlasShelfNotice);
  end;
end;

procedure TShelfWindow.FrameAction(ASender: TObject; AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry);
var
  mNotice: string;
begin
  mNotice := TAtlasShelfView.NoticeText(Execute(AAction, AEntry));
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

class procedure TAtlasIdeShelf.Install(const AServices: TAtlasShelfWindowServices);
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
