/// <summary>Bereitstellung eines Projekts aus dem Abschnitt Deployment der .dproj, ohne Open Tools API.</summary>
/// <remarks>
/// Bereitstellung eines Projekts aus der .dproj (#2659), ohne Open Tools API: Der Abschnitt &lt;Deployment&gt; nennt je
/// &lt;DeployFile LocalName="…" Configuration="…"&gt; mit &lt;Platform Name="…"&gt; die Dateien des Deployment
/// Managers. Die Schnittstelle der IDE dafür (DeploymentAPI) ist nicht gesichert; die .dproj liest die IDE vor jedem
/// Build ohnehin von der Platte. Nicht gespeicherte Änderungen im Deployment Manager sieht die Prüfung deshalb erst
/// nach dem Speichern.
/// - Eine Datei gilt für Konfiguration und Plattform, wenn ihre Configuration (leer = alle) passt, die Plattform
///   aufgeführt und nicht mit &lt;Enabled&gt;false&lt;/Enabled&gt; abgeschaltet ist und die Datei selbst nicht
///   Enabled="false" trägt. Groß-/Kleinschreibung egal.
/// - Ohne Abschnitt &lt;Deployment&gt; weiß die Prüfung nichts (False), mit leerer Bereitstellung ist sie leer (True).
/// </remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.DeliveryProject;

interface

type
  /// <summary>Liest die bereitgestellten Dateien aus dem Text einer .dproj.</summary>
  TAtlasDeliveryProject = class
  public
    /// <summary>Lokale Namen (wie in der .dproj, auch mit Pfad und $(BDS)) der Dateien, die ADprojText für
    /// AConfiguration und APlatform bereitstellt; False ohne Abschnitt Deployment.</summary>
    class function Deployed(const ADprojText, AConfiguration, APlatform: string;
      out AFiles: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Xml;

type
  /// <summary>Stand beim Lesen eines Elements DeployFile.</summary>
  TFileScan = record
    InFile: Boolean;
    Local: string;
    Applies: Boolean;
    OnPlatform: Boolean;
    PlatformOn: Boolean;
    InPlatform: Boolean;
    InEnabled: Boolean;
    /// <summary>Starttag AXml: DeployFile beginnt eine Datei, Platform und Enabled prüfen deren Plattform.</summary>
    procedure Start(const AXml: TXmlCursor; const AConfiguration, APlatform: string);
    /// <summary>Text eines Elements Enabled der gesuchten Plattform.</summary>
    procedure Text(const AValue: string);
    /// <summary>Endtag AName: True, wenn damit eine Datei endet, die für Konfiguration und Plattform gilt.</summary>
    function Finish(const AName: string): Boolean;
  end;

procedure TFileScan.Start(const AXml: TXmlCursor; const AConfiguration, APlatform: string);
var
  mConfiguration: string;
begin
  if SameText(AXml.Name, 'DeployFile') then
  begin
    mConfiguration := Trim(AXml.Attribute('Configuration'));
    InFile := not AXml.SelfClosing;
    Local := AXml.Attribute('LocalName');
    Applies := ((mConfiguration = '') or SameText(mConfiguration, AConfiguration)) and
      not SameText(Trim(AXml.Attribute('Enabled')), 'false');
    OnPlatform := False;
    PlatformOn := True;
    InPlatform := False;
    InEnabled := False;
  end
  else if InFile and SameText(AXml.Name, 'Platform') then
  begin
    // Nur das Element der gesuchten Plattform zählt, auch für seinen Schalter Enabled.
    InPlatform := SameText(Trim(AXml.Attribute('Name')), APlatform);
    OnPlatform := OnPlatform or InPlatform;
  end
  else if InPlatform and SameText(AXml.Name, 'Enabled') then
  begin
    InEnabled := True;
  end;
end;

procedure TFileScan.Text(const AValue: string);
begin
  if InEnabled then
  begin
    PlatformOn := not SameText(Trim(AValue), 'false');
    InEnabled := False;
  end;
end;

function TFileScan.Finish(const AName: string): Boolean;
begin
  Result := False;
  if SameText(AName, 'Platform') then
  begin
    InPlatform := False;
  end
  else if SameText(AName, 'DeployFile') then
  begin
    Result := InFile and Applies and OnPlatform and PlatformOn and (Local <> '');
    InFile := False;
  end;
end;

class function TAtlasDeliveryProject.Deployed(const ADprojText, AConfiguration, APlatform: string;
  out AFiles: TArray<string>): Boolean;
var
  mXml: TXmlCursor;
  mScan: TFileScan;
begin
  AFiles := nil;
  Result := False;
  mScan := Default(TFileScan);
  mXml.Init(ADprojText);
  while mXml.Next do
  begin
    case mXml.Kind of
      TXmlNodeKind.StartTag:
        if SameText(mXml.Name, 'Deployment') then
        begin
          Result := True;
        end
        else
        begin
          mScan.Start(mXml, AConfiguration, APlatform);
        end;
      TXmlNodeKind.Text:
        mScan.Text(mXml.Value);
      TXmlNodeKind.EndTag:
        if mScan.Finish(mXml.Name) then
        begin
          AFiles := AFiles + [mScan.Local];
        end;
    else
      // Ende des Dokuments: nichts zu tun.
    end;
  end;
end;

end.
