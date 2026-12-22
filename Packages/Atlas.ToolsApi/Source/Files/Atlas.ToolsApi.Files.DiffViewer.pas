/// <summary>Eigener Betrachter für Unterschiede in der IDE (IOTACustomDifferenceManager), aus Namen und
/// Rückruf.</summary>
/// <remarks>
/// Eigener Betrachter für Unterschiede (#3954): Die IDE bietet ihn neben ihrem eingebauten an und übergibt ihm beide
/// Seiten als Datenstrom. Der Aufrufer nennt nur Kennung, Anzeigenamen (jedes Mal neu gelesen, also in der aktuellen
/// Sprache) und den Rückruf; er bekommt beide Seiten als Text.
/// - Register liefert eine Anmeldung für den Scope des Moduls; Revoke meldet den Betrachter ab. Danach erreicht die
///   IDE den Rückruf nicht mehr, auch wenn sie den Betrachter noch hält (Regel 3).
/// - Eine Ausnahme im Rückruf bleibt hier (TAtlasGuard): Sie träfe sonst den Verlauf der IDE.
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Files.DiffViewer;

interface

uses
  Winapi.ActiveX,
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Eine Seite des Vergleichs, wie die IDE sie nennt.</summary>
  TAtlasDiffSide = record
    /// <summary>Anzeigename, z. B. der Name der Fassung.</summary>
    Caption: string;
    FileName: string;
    Text: string;
  end;
  /// <summary>Zeigt den Unterschied von ALeft nach ARight.</summary>
  TAtlasDiffShow = reference to procedure(const ALeft, ARight: TAtlasDiffSide);

  /// <summary>Was die IDE über einen Betrachter wissen will.</summary>
  TAtlasDiffViewerInfo = record
    /// <summary>Feste Kennung; die IDE merkt sich darüber die Wahl.</summary>
    Name: string;
    /// <summary>Name in der Auswahl der IDE.</summary>
    DisplayName: TFunc<string>;
    /// <summary>Funktion, der die Zeit im Rückruf zugerechnet wird.</summary>
    Feature: TAtlasFeature;
    Show: TAtlasDiffShow;
  end;

  /// <summary>Meldet eigene Differenzbetrachter bei der IDE an.</summary>
  TAtlasIdeDiffViewer = class
  public
    /// <summary>Meldet den Betrachter AInfo bei der IDE an; nil, wenn sie keine eigenen Betrachter kennt.</summary>
    class function Register(const AInfo: TAtlasDiffViewerInfo): IAtlasRegistration; static;
    /// <summary>Betrachter AInfo ohne Anmeldung.</summary>
    class function New(const AInfo: TAtlasDiffViewerInfo): IOTACustomDifferenceViewer; static;
    /// <summary>Löst die Rückrufe von AViewer aus New bzw. Register; die IDE darf ihn danach noch halten.</summary>
    class procedure Disconnect(const AViewer: IOTACustomDifferenceViewer); static;
    /// <summary>Ganzer Text aus AStream ab dem Anfang; '' ohne Datenstrom.</summary>
    class function ReadText(const AStream: IStream): string; static;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Registration;

const
  /// <summary>Lesegröße je Aufruf des Datenstroms.</summary>
  cChunkBytes = 65536;

type
  /// <summary>Betrachter für die IDE; Name und Rückruf kommen vom Aufrufer.</summary>
  TDiffViewer = class(TNotifierObject, IOTANotifier, IOTABaseCustomDifferenceViewer, IOTACustomDifferenceViewer)
  private
    FInfo: TAtlasDiffViewerInfo;
    /// <summary>Anzeigename nach dem Lösen und wenn der Rückruf scheitert; anfangs die Kennung.</summary>
    FLastName: string;
  public
    constructor Create(const AInfo: TAtlasDiffViewerInfo);
    /// <summary>Löst alle Rückrufe; ShowDifference tut danach nichts mehr, der Name bleibt als Text.</summary>
    procedure Disconnect;
    function GetDisplayName: string;
    function GetName: string;
    procedure ShowDifference(const Left, Right: IStream; const LeftDisplayName, RightDisplayName, LeftFileName,
      RightFileName: string; LeftFlag, RightFlag: TOTADiffFlag);
  end;

  /// <summary>Anmeldung eines Betrachters; hält ihn, bis sie gelöst ist.</summary>
  TViewerRegistration = class(TAtlasRegistration)
  private
    FViewer: IOTACustomDifferenceViewer;
    FIndex: Integer;
  protected
    procedure DoRevoke; override;
  public
    constructor Create(const AManager: IOTACustomDifferenceManager; const AInfo: TAtlasDiffViewerInfo);
  end;

/// <summary>Seite aus Datenstrom und Namen; ohne Anzeigenamen gilt der Dateiname.</summary>
function SideOf(const AStream: IStream; const ACaption, AFileName: string): TAtlasDiffSide;
begin
  Result.Caption := ACaption;
  if ACaption = '' then
  begin
    Result.Caption := ExtractFileName(AFileName);
  end;
  Result.FileName := AFileName;
  Result.Text := TAtlasIdeDiffViewer.ReadText(AStream);
end;

{ TDiffViewer }

constructor TDiffViewer.Create(const AInfo: TAtlasDiffViewerInfo);
begin
  inherited Create;
  FInfo := AInfo;
  FLastName := AInfo.Name;
end;

procedure TDiffViewer.Disconnect;
begin
  // Die IDE kann den Betrachter länger halten als das Modul, zu dem die Rückrufe gehören.
  FLastName := GetDisplayName;
  FInfo.Show := nil;
  FInfo.DisplayName := nil;
end;

function TDiffViewer.GetDisplayName: string;
begin
  Result := FLastName;
  try
    if Assigned(FInfo.DisplayName) then
    begin
      Result := FInfo.DisplayName();
    end;
  except
    // Die IDE fragt beim Aufbau ihres Menüs: Eine Ausnahme darf sie nie erreichen.
    on E: Exception do
    begin
      TAtlasGuard.Report(FInfo.Feature, E);
    end;
  end;
end;

function TDiffViewer.GetName: string;
begin
  Result := FInfo.Name;
end;

// Die Signatur gibt die Open Tools API vor (IOTACustomDifferenceViewer).
// lsp-ignore: metric-parameter-count
procedure TDiffViewer.ShowDifference(const Left, Right: IStream; const LeftDisplayName, RightDisplayName, LeftFileName,
  RightFileName: string; LeftFlag, RightFlag: TOTADiffFlag);
begin
  if not Assigned(FInfo.Show) then
  begin
    Exit;
  end;
  try
    if not TAtlasGuard.Disabled(FInfo.Feature) then
    begin
      // Die Datenströme gelten nur während des Aufrufs.
      FInfo.Show(SideOf(Left, LeftDisplayName, LeftFileName), SideOf(Right, RightDisplayName, RightFileName));
    end;
  except
    // Eine Ausnahme beim Lesen oder Anzeigen darf die IDE nie erreichen.
    on E: Exception do
      TAtlasGuard.Report(FInfo.Feature, E);
  end;
end;

{ TViewerRegistration }

constructor TViewerRegistration.Create(const AManager: IOTACustomDifferenceManager; const AInfo: TAtlasDiffViewerInfo);
begin
  inherited Create;
  FViewer := TAtlasIdeDiffViewer.New(AInfo);
  FIndex := AManager.RegisterCustomDifferenceViewer(FViewer);
end;

procedure TViewerRegistration.DoRevoke;
var
  mManager: IOTACustomDifferenceManager;
begin
  TAtlasIdeDiffViewer.Disconnect(FViewer);
  // Beim Beenden kann der Dienst schon weg sein.
  if Supports(BorlandIDEServices, IOTACustomDifferenceManager, mManager) then
  begin
    mManager.UnRegisterCustomDifferenceViewer(FIndex);
  end;
  FViewer := nil;
end;

{ TAtlasIdeDiffViewer }

class function TAtlasIdeDiffViewer.New(const AInfo: TAtlasDiffViewerInfo): IOTACustomDifferenceViewer;
begin
  Result := TDiffViewer.Create(AInfo);
end;

class procedure TAtlasIdeDiffViewer.Disconnect(const AViewer: IOTACustomDifferenceViewer);
begin
  (AViewer as TDiffViewer).Disconnect;
end;

class function TAtlasIdeDiffViewer.Register(const AInfo: TAtlasDiffViewerInfo): IAtlasRegistration;
var
  mManager: IOTACustomDifferenceManager;
begin
  Result := nil;
  if Supports(BorlandIDEServices, IOTACustomDifferenceManager, mManager) then
  begin
    Result := TViewerRegistration.Create(mManager, AInfo);
  end;
end;

class function TAtlasIdeDiffViewer.ReadText(const AStream: IStream): string;
var
  mPosition: UInt64;
  mBytes: TBytes;
  mRead: FixedUInt;
  mCount: Integer;
begin
  Result := '';
  if AStream = nil then
  begin
    Exit;
  end;
  // Die IDE hat den Datenstrom gerade erst gefüllt: Er kann am Ende stehen.
  AStream.Seek(0, STREAM_SEEK_SET, mPosition);
  mBytes := nil;
  mCount := 0;
  repeat
    SetLength(mBytes, mCount + cChunkBytes);
    mRead := 0;
    if Failed(AStream.Read(@mBytes[mCount], cChunkBytes, @mRead)) then
    begin
      mRead := 0;
    end;
    Inc(mCount, Integer(mRead));
  until mRead = 0;
  SetLength(mBytes, mCount);
  Result := TAtlasTextFile.Decode(mBytes).Text;
end;

end.
