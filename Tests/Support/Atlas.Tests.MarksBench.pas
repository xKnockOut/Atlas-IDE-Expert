unit Atlas.Tests.MarksBench;

// Prüfstand der Lesezeichen (#4449): eigener Ordner mit Projektdatei, Texte je Datei im Speicher, IDE-Attrappe
// (Atlas.Tests.MarksIde) und Dienste von Base, die Meldungen, Statusfeld, Sprünge und Auffrischen der Rinne
// mitschreiben. Einstellungen stehen für die Dauer des Tests fest: benannte und schnelle Lesezeichen an.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.Tests.MarksIde;

type
  /// <summary>Umgebung der Lesezeichen für einen Test.</summary>
  TTestMarksBench = class
  private
    FFolder: string;
    FLanguage: TAtlasLanguage;
    FSource: TAtlasSettingsSource;
    FTexts: TDictionary<string, string>;
    FFake: TTestMarksIde;
    FIde: IAtlasMarksIde;
  public
    /// <summary>Projekt jeder Datei; '' = keins.</summary>
    Project: string;
    /// <summary>Meldungen, je Zeile eine.</summary>
    Messages: string;
    /// <summary>Hinweis im Statusfeld.</summary>
    Status: string;
    /// <summary>Zuletzt gesetztes Zusatzfeld im Statusfeld.</summary>
    Item: TAtlasStatusExtra;
    /// <summary>Sprünge als „Datei.pas:Zeile;“, mit Spalte „Datei.pas:Zeile:Spalte;“ (0-basiert).</summary>
    Opened: string;
    /// <summary>So oft wurde die Rinne neu gezeichnet.</summary>
    Redrawn: Integer;
    /// <summary>Per Rechtsklick in der Rinne gewählte Zeile; -1 ohne.</summary>
    ClickedLine: Integer;
    /// <summary>Legt Ordner, Attrappe und Einstellungen an; die aktive Ansicht zeigt Kunde.pas mit Code.</summary>
    constructor Create;
    /// <summary>Entfernt den Ordner und setzt Einstellungen und Sprache zurück.</summary>
    destructor Destroy; override;
    /// <summary>Programmtext mit der Methode Laden: Pruefen in Zeile 8, Speichern in 9, FreeAndNil in 10.</summary>
    class function Code: string; static;
    /// <summary>Pfad der Datei AName im Ordner.</summary>
    function FileOf(const AName: string): string;
    /// <summary>Kunde.pas im Ordner.</summary>
    function UnitFile: string;
    /// <summary>Text der Datei setzen; '' = Datei fehlt.</summary>
    procedure Put(const AFileName, AText: string);
    /// <summary>Dienste von Base auf diesem Prüfstand.</summary>
    function Base: TAtlasMarksBase;
    /// <summary>Benannte und schnelle Lesezeichen ein- bzw. ausschalten.</summary>
    procedure Switch(ANamed, AQuick: Boolean);
    /// <summary>Einstellungen des Moduls lesen.</summary>
    function Settings: TAtlasMarksValues;
    /// <summary>Einstellungen des Moduls setzen.</summary>
    procedure Use(const AValues: TAtlasMarksValues);
    /// <summary>Lesezeichen des Projekts, wie sie auf der Platte stehen.</summary>
    function Stored: TAtlasBookmarkList;
    /// <summary>IDE-Attrappe.</summary>
    property Fake: TTestMarksIde read FFake;
    /// <summary>Dieselbe Attrappe als Vertrag.</summary>
    property Ide: IAtlasMarksIde read FIde;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder;

const
  cCaretLine = 8;

{ TTestMarksBench }

constructor TTestMarksBench.Create;
begin
  inherited Create;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSource := TTestSettings.UseDefaults;
  Switch(True, True);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMarks' + IntToStr(Random(MaxInt)));
  ForceDirectories(FFolder);
  Project := FileOf('Demo.dproj');
  FTexts := TDictionary<string, string>.Create;
  Put(UnitFile, Code);
  FFake := TTestMarksIde.Create;
  FIde := FFake;
  FFake.Active(UnitFile, cCaretLine);
  ClickedLine := -1;
end;

destructor TTestMarksBench.Destroy;
begin
  Item := Default(TAtlasStatusExtra);
  FFake := nil;
  FIde := nil;
  FTexts.Free;
  TTestTempFolder.Remove(FFolder);
  TAtlasSettings.Use(FSource);
  TAtlasStrings.Language := FLanguage;
  inherited Destroy;
end;

class function TTestMarksBench.Code: string;
begin
  Result := string.Join(#13#10, TArray<string>.Create('unit Kunde;', '', 'interface', '', 'implementation', '',
    'procedure Laden;', 'begin', '  Pruefen;', '  Speichern;', '  FreeAndNil(mListe);', 'end;', '', 'end.'));
end;

function TTestMarksBench.FileOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

function TTestMarksBench.UnitFile: string;
begin
  Result := FileOf('Kunde.pas');
end;

procedure TTestMarksBench.Put(const AFileName, AText: string);
begin
  FTexts.AddOrSetValue(AFileName, AText);
end;

function TTestMarksBench.Base: TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  Result.Message :=
    procedure(AText: string)
    begin
      Messages := Messages + AText + sLineBreak;
    end;
  Result.Status :=
    procedure(AText: string)
    begin
      Status := AText;
    end;
  Result.StatusItem :=
    procedure(AItem: TAtlasStatusExtra)
    begin
      Item := AItem;
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    var
      mText: string;
    begin
      Result := '';
      if FTexts.TryGetValue(AFileName, mText) then
      begin
        Result := mText;
      end;
    end;
  Result.ProjectOf :=
    function(const AFileName: string): string
    begin
      Result := Project;
    end;
  Result.TakeLine :=
    function(const AFileName: string; out ALine: Integer): Boolean
    begin
      ALine := ClickedLine;
      Result := ClickedLine >= 0;
    end;
  Result.InvalidateGutter :=
    procedure
    begin
      Inc(Redrawn);
    end;
  Result.Open :=
    procedure(const AFileName: string; ALine: Integer)
    begin
      Opened := Opened + Format('%s:%d;', [ExtractFileName(AFileName), ALine]);
    end;
  Result.OpenAt :=
    procedure(const AFileName: string; ALine, AColumn: Integer)
    begin
      Opened := Opened + Format('%s:%d:%d;', [ExtractFileName(AFileName), ALine, AColumn]);
    end;
end;

procedure TTestMarksBench.Switch(ANamed, AQuick: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Stored;
  mSettings.BookmarksNamed := ANamed;
  mSettings.QuickBookmarks := AQuick;
  TAtlasSettings.Update(mSettings);
end;

function TTestMarksBench.Settings: TAtlasMarksValues;
begin
  Result := TAtlasMarksSettings.Stored;
end;

procedure TTestMarksBench.Use(const AValues: TAtlasMarksValues);
begin
  TAtlasMarksSettings.Update(AValues);
end;

function TTestMarksBench.Stored: TAtlasBookmarkList;
begin
  TAtlasBookmarks.Load(Project, Settings.BookmarksShared, Result);
end;

end.
