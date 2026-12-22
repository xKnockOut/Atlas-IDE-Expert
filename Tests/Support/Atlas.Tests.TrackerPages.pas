/// <summary>Fake-Transport für Tests seitenweiser Tracker-Abfragen (#2139).</summary>
/// <remarks>
/// Antwortet auf GET je Adresse mit einem festen Text; unbekannte Adressen
/// liefern 404. Calls nennt die gefragten Adressen in ihrer Reihenfolge.</remarks>
unit Atlas.Tests.TrackerPages;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Transport mit festen Antworten je Adresse.</summary>
  TTrackerPages = class(TInterfacedObject, IAtlasCiTransport)
  strict private
    /// <summary>Text je Adresse; Status 200.</summary>
    FTexts: TDictionary<string, string>;
    /// <summary>Abweichender Status je Adresse.</summary>
    FStatus: TDictionary<string, Integer>;
    /// <summary>Gefragte Adressen.</summary>
    FCalls: TList<string>;
    /// <summary>Längste Zeitgrenze einer Anfrage.</summary>
    FLongest: Integer;
    /// <summary>Läuft bei jeder Anfrage; nil ohne.</summary>
    FOnGet: TProc;
  public
    /// <summary>Transport ohne Antworten.</summary>
    constructor Create;
    /// <summary>Gibt die Tabellen frei.</summary>
    destructor Destroy; override;
    /// <summary>AText als Antwort 200 auf AUrl.</summary>
    procedure Answer(const AUrl, AText: string);
    /// <summary>Status AStatus ohne Text auf AUrl.</summary>
    procedure Reject(const AUrl: string; AStatus: Integer);
    /// <summary>Gefragte Adressen, durch „ | “ getrennt.</summary>
    function Calls: string;
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <summary>JSON-Array aus ACount-mal AItem; „%d“ darin wird zur Nummer ab AFirst.</summary>
    class function Items(const AItem: string; AFirst, ACount: Integer): string; static;
    /// <summary>Aufruf über ATransport beim Tracker AProvider mit 5 Sekunden Zeit.</summary>
    class function CallOf(const ATransport: IAtlasCiTransport; const AProvider, AUrl, AProject: string):
      TAtlasTrackerCall; static;
    /// <summary>Längste Zeitgrenze einer Anfrage in Millisekunden.</summary>
    property Longest: Integer read FLongest;
    /// <summary>Läuft bei jeder Anfrage; nil ohne.</summary>
    property OnGet: TProc read FOnGet write FOnGet;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Zeitgrenze der Aufrufe in Tests.</summary>
  cTimeoutMs = 5000;
  /// <summary>Antwort auf unbekannte Adressen.</summary>
  cNotFound = 404;
  /// <summary>Antwort auf bekannte Adressen.</summary>
  cOk = 200;

{ TTrackerPages }

constructor TTrackerPages.Create;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create;
  FStatus := TDictionary<string, Integer>.Create;
  FCalls := TList<string>.Create;
end;

destructor TTrackerPages.Destroy;
begin
  FCalls.Free;
  FStatus.Free;
  FTexts.Free;
  inherited Destroy;
end;

procedure TTrackerPages.Answer(const AUrl, AText: string);
begin
  FTexts.AddOrSetValue(AUrl, AText);
end;

procedure TTrackerPages.Reject(const AUrl: string; AStatus: Integer);
begin
  FStatus.AddOrSetValue(AUrl, AStatus);
end;

function TTrackerPages.Calls: string;
begin
  Result := string.Join(' | ', FCalls.ToArray);
end;

function TTrackerPages.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  FCalls.Add(AUrl);
  FLongest := Max(FLongest, ATimeoutMs);
  if Assigned(FOnGet) then
  begin
    FOnGet();
  end;
  AError := TAtlasCiFetchError.None;
  if not FStatus.TryGetValue(AUrl, AStatus) then
  begin
    AStatus := cNotFound;
    if FTexts.ContainsKey(AUrl) then
    begin
      AStatus := cOk;
    end;
  end;
  if not FTexts.TryGetValue(AUrl, AText) then
  begin
    AText := '';
  end;
  Result := True;
end;

class function TTrackerPages.Items(const AItem: string; AFirst, ACount: Integer): string;
var
  mItems: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mItems, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mItems[mIndex] := AItem.Replace('%d', IntToStr(AFirst + mIndex));
  end;
  Result := '[' + string.Join(',', mItems) + ']';
end;

class function TTrackerPages.CallOf(const ATransport: IAtlasCiTransport; const AProvider, AUrl,
  AProject: string): TAtlasTrackerCall;
begin
  Result := TAtlasTrackerCall.Create(TAtlasTrackerTarget.Create(AProvider, AUrl, AProject, ''), ATransport,
    cTimeoutMs);
end;

end.
