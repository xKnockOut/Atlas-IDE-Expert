/// <summary>Fenster „Atlas-Beiseitegelegt“ in der IDE: Blöcke ablegen, auflisten und wieder anwenden.</summary>
/// <remarks>
/// Fenster „Atlas-Beiseitegelegt“ (#898) in der IDE:
/// - Take legt einen Block ab, den die Änderungsmarken übergeben; ein offenes Fenster zeigt ihn sofort.
/// - Show liest die Ablage der geöffneten Projektgruppe und zeigt das Fenster.
/// - Die Befehle des Fensters führen die Abläufe des Features (IAtlasShelfFlow) aus, danach liest das Fenster die
///   Liste neu und zeigt den Hinweis in der Statuszeile.
/// - Wechselt das Projekt, zeigt ein offenes Fenster dessen Ablage (TAtlasIdeOpenWatch).
/// - Ablauf und Ablage reicht die Shell als TAtlasShelfWindowServices herein und gibt das Fenster beim Abmelden frei
///   (Regel 3); ein Ablauf, der dann noch läuft, fasst es nicht mehr an.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shelf.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow,
  Atlas.IDE.VersionControl.Shelf.Hosting.Frame;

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

  /// <summary>Ablage „Beiseitegelegt“ in der IDE mit ihrem Fenster; gehört der Shell.</summary>
  TAtlasIdeShelf = class
  private
    FServices: TAtlasShelfWindowServices;
    FDock: TAtlasFrameDock;
    /// <summary>Gilt, solange es das Fenster gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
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

implementation

uses
  Vcl.Forms,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts,
  Atlas.IDE.VersionControl.Shelf.Hosting.View;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasShelf';

{ TAtlasIdeShelf }

constructor TAtlasIdeShelf.Create(const AServices: TAtlasShelfWindowServices);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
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

destructor TAtlasIdeShelf.Destroy;
var
  mFrame: TAtlasShelfFrame;
begin
  FAlive.Kill;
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

function TAtlasIdeShelf.Frame: TAtlasShelfFrame;
begin
  Result := TAtlasShelfFrame(FDock.Frame);
end;

procedure TAtlasIdeShelf.Wire(AFrame: TAtlasShelfFrame);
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

procedure TAtlasIdeShelf.Refresh;
begin
  if Frame <> nil then
  begin
    Wire(Frame);
  end;
end;

procedure TAtlasIdeShelf.Show;
begin
  FDock.Show;
  Refresh;
end;

procedure TAtlasIdeShelf.Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
  const ARevert: TFunc<Boolean>);
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  FServices.Flow.Take(AFileName, ABase, AHunk, ARevert,
    procedure
    begin
      // Die Kennung der Basis kommt aus dem Hintergrund: Inzwischen kann die Ablage ausgeschaltet sein.
      if mAlive.Alive then
      begin
        Refresh;
      end;
    end);
end;

function TAtlasIdeShelf.Execute(AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry): TAtlasShelfNotice;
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

procedure TAtlasIdeShelf.FrameAction(ASender: TObject; AAction: TAtlasShelfAction; const AEntry: TAtlasShelfEntry);
var
  mAlive: IAtlasRequestAlive;
  mNotice: string;
begin
  mAlive := FAlive;
  mNotice := TAtlasShelfView.NoticeText(Execute(AAction, AEntry));
  // Solange eine Frage offen ist, kann das Modul die Ablage freigeben.
  if not mAlive.Alive then
  begin
    Exit;
  end;
  // Ein Dialog dazwischen kann das Fenster geschlossen haben.
  Refresh;
  if Frame <> nil then
  begin
    Frame.ShowNotice(mNotice);
  end;
end;

procedure TAtlasIdeShelf.ApplyTheme;
begin
  FDock.ApplyTheme;
end;

end.
