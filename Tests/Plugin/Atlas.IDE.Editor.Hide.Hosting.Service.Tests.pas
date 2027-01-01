/// <summary>Ausblenden am Element (#628) ohne IDE: Menü für überlagerte Elemente an- und abmelden, Einstellung
/// ausblenden, „Rückgängig“ aus einer Benachrichtigung, die das Objekt überlebt.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht. Die Hinweise sammelt die
/// Zentrale nur (Collect), es erscheint kein Fenster.</remarks>
unit Atlas.IDE.Editor.Hide.Hosting.Service.Tests;

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Hide.Hosting.Service;

type
  /// <summary>Gezeichnete Elemente: merkt sich nur das angemeldete Menü und zählt die Abgleiche.</summary>
  THideElementsFake = class(TInterfacedObject, IAtlasEditorElements)
  public
    /// <summary>Angemeldetes Menü; nil ohne.</summary>
    Menu: TAtlasOverlayMenuProc;
    /// <summary>So oft wurden die Treffer vergessen.</summary>
    Resets: Integer;
    /// <inheritdoc/>
    procedure Painted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
    /// <inheritdoc/>
    function Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
    /// <inheritdoc/>
    function FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
    /// <inheritdoc/>
    function OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
    /// <inheritdoc/>
    function TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
    /// <inheritdoc/>
    procedure Reset;
    /// <inheritdoc/>
    procedure SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
  end;

  /// <summary>Teamdatei, die es nicht gibt.</summary>
  THideTeamFileFake = class(TInterfacedObject, IAtlasHideTeamFile)
  public
    /// <inheritdoc/>
    function Folder(out AFileName: string): string;
    /// <inheritdoc/>
    function Add(const ASetting, APlaceFile, AAnchor: string; out AFileName: string;
      out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
    /// <inheritdoc/>
    function Remove(const AFileName, ASetting, APlaceFile, AAnchor: string): Boolean;
  end;

  /// <summary>Lebensdauer des Ausblendens und seiner späten Aufrufe.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHideServiceTests = class
  private
    FSource: TAtlasSettingsSource;
    FStored: TAtlasPluginSettings;
    FUpdates: Integer;
    FElements: THideElementsFake;
    FElementsRef: IAtlasEditorElements;
    FHide: TAtlasIdeHide;
    /// <summary>Einstellungen aus FStored; jedes Speichern zählt FUpdates.</summary>
    procedure UseSettings;
  public
    /// <summary>Legt das Ausblenden mit Attrappen an; Hinweise werden nur gesammelt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei und setzt Quelle und Zentrale zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Das Menü für überlagerte Elemente ist angemeldet, solange das Objekt lebt.</summary>
    [Test]
    procedure OverlayMenuLivesWithObject;
    /// <summary>Eine Einstellung wird ausgeschaltet und gemeldet; beim zweiten Mal ist sie schon aus.</summary>
    [Test]
    procedure HidesSettingOnce;
    /// <summary>„Rückgängig“ einer Benachrichtigung tut nach der Freigabe nichts mehr.</summary>
    [Test]
    procedure UndoAfterFreeDoesNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources;

const
  cKey = 'WelcomePageWhatsNew';

{ THideElementsFake }

procedure THideElementsFake.Painted(const ATarget: TAtlasHideTarget; const ARect: TRect;
  ATopRow, ALineHeight: Integer);
begin
  // Hier zeichnet niemand.
end;

function THideElementsFake.Hidden(AElement: TAtlasDrawnElement; const AFileName, AAnchor: string): Boolean;
begin
  Result := False;
end;

function THideElementsFake.FileHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
begin
  Result := False;
end;

function THideElementsFake.OnLine(const AFileName: string; ALine: Integer): TArray<TAtlasHideTarget>;
begin
  Result := nil;
end;

function THideElementsFake.TakeClick(const AFileName: string; out ATargets: TArray<TAtlasHideTarget>): Boolean;
begin
  ATargets := nil;
  Result := False;
end;

procedure THideElementsFake.Reset;
begin
  Inc(Resets);
end;

procedure THideElementsFake.SetOverlayMenu(const AProc: TAtlasOverlayMenuProc);
begin
  Menu := AProc;
end;

{ THideTeamFileFake }

function THideTeamFileFake.Folder(out AFileName: string): string;
begin
  AFileName := '';
  Result := '';
end;

function THideTeamFileFake.Add(const ASetting, APlaceFile, AAnchor: string; out AFileName: string;
  out AFailure: TAtlasHideTeamFileFailure; out AError: string): Boolean;
begin
  AFileName := '';
  AError := '';
  AFailure := TAtlasHideTeamFileFailure.NoProject;
  Result := False;
end;

function THideTeamFileFake.Remove(const AFileName, ASetting, APlaceFile, AAnchor: string): Boolean;
begin
  Result := False;
end;

{ TAtlasHideServiceTests }

procedure TAtlasHideServiceTests.UseSettings;
var
  mSource: TAtlasSettingsSource;
begin
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := FStored;
    end;
  mSource.Stored :=
    function: TAtlasPluginSettings
    begin
      Result := FStored;
    end;
  mSource.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      FStored := ASettings;
      Inc(FUpdates);
    end;
  TAtlasSettings.Use(mSource);
end;

procedure TAtlasHideServiceTests.Setup;
var
  mTeamFile: IAtlasHideTeamFile;
begin
  FSource := TAtlasSettings.Source;
  FStored := TAtlasPluginSettings.Defaults;
  FUpdates := 0;
  UseSettings;
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
  TAtlasNotificationCenter.DefaultCenter.SetMode(TAtlasNotificationSources.cHidden, TAtlasNotificationMode.Collect);
  FElements := THideElementsFake.Create;
  FElementsRef := FElements;
  mTeamFile := THideTeamFileFake.Create;
  FHide := TAtlasIdeHide.Create(mTeamFile, FElementsRef, nil);
end;

procedure TAtlasHideServiceTests.TearDown;
begin
  FreeAndNil(FHide);
  FElementsRef := nil;
  FElements := nil;
  TAtlasNotificationCenter.ReleaseDefault;
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  FStored := Default(TAtlasPluginSettings);
end;

procedure TAtlasHideServiceTests.OverlayMenuLivesWithObject;
begin
  Assert.IsTrue(Assigned(FElements.Menu), 'angemeldet');
  // Ohne Elemente erscheint kein Menü.
  FElements.Menu(nil, TPoint.Create(0, 0));
  FreeAndNil(FHide);
  Assert.IsFalse(Assigned(FElements.Menu), 'abgemeldet');
end;

procedure TAtlasHideServiceTests.HidesSettingOnce;
begin
  Assert.IsTrue(FHide.HideSetting(cKey, TPoint.Create(0, 0)));
  Assert.AreEqual(1, FUpdates);
  Assert.AreEqual(1, FElements.Resets);
  Assert.IsFalse(FHide.HideSetting(cKey, TPoint.Create(0, 0)), 'schon aus');
  Assert.AreEqual(1, FUpdates);
end;

procedure TAtlasHideServiceTests.UndoAfterFreeDoesNothing;
var
  mItems: TArray<IAtlasNotification>;
begin
  Assert.IsTrue(FHide.HideSetting(cKey, TPoint.Create(0, 0)));
  mItems := TAtlasNotificationCenter.Default.Items(TAtlasNotificationSources.cHidden);
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual(1, Integer(Length(mItems[0].Actions)));
  FreeAndNil(FHide);
  TAtlasNotificationCenter.Default.RunAction(mItems[0].Id, 0);
  Assert.AreEqual(1, FUpdates, 'nichts zurückgenommen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHideServiceTests);

end.
