/// <summary>Merkt je Projekt, ob „Projektaufgaben einrichten“ (#2298) angeboten wird.</summary>
/// <remarks>Die Willkommensseite fragt bei jedem Neuaufbau; die Antwort bleibt je Projekt cKeepMs stehen, damit nicht
/// jedes Mal Ordner und CI-Dateien gelesen werden. Wann überhaupt gefragt wird, entscheidet der Aufrufer.</remarks>
unit Atlas.IDE.Build.Tasks.Providers.SetupOffer;

interface

uses
  Atlas.IDE.Build.Tasks.Contract.Setup;

type
  /// <summary>Gemerkte Antworten im Speicher.</summary>
  TAtlasTaskSetupOffer = class(TInterfacedObject, IAtlasTaskSetupOffer)
  public const
    /// <summary>So lange gilt eine gemerkte Antwort, in Millisekunden.</summary>
    cKeepMs = 30000;
  private type
    /// <summary>Gemerkte Antwort für ein Projekt.</summary>
    TAnswer = record
      /// <summary>Projekt (.dproj), ohne Groß-/Kleinschreibung verglichen.</summary>
      Project: string;
      /// <summary>Zeit der Antwort nach Clock.</summary>
      Stamp: UInt64;
      /// <summary>Die Antwort.</summary>
      Value: Boolean;
    end;
  private
    FHost: TAtlasTaskSetupOfferHost;
    FAnswers: TArray<TAnswer>;
    /// <summary>Stelle der Antwort für AProject; -1 = keine.</summary>
    function IndexOf(const AProject: string): Integer;
    /// <summary>Merkt AValue für AProject mit der jetzigen Zeit.</summary>
    procedure Remember(const AProject: string; AValue: Boolean);
  public
    /// <summary>AHost: Suche und Uhr.</summary>
    constructor Create(const AHost: TAtlasTaskSetupOfferHost);
    /// <inheritdoc/>
    function Offered(const AProject: string): Boolean;
    /// <inheritdoc/>
    procedure Forget;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTaskSetupOffer }

constructor TAtlasTaskSetupOffer.Create(const AHost: TAtlasTaskSetupOfferHost);
begin
  inherited Create;
  FHost := AHost;
end;

function TAtlasTaskSetupOffer.IndexOf(const AProject: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FAnswers) do
  begin
    if SameText(FAnswers[mIndex].Project, AProject) then
    begin
      Result := mIndex;
      Exit;
    end;
  end;
end;

procedure TAtlasTaskSetupOffer.Remember(const AProject: string; AValue: Boolean);
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AProject);
  if mIndex < 0 then
  begin
    SetLength(FAnswers, Length(FAnswers) + 1);
    mIndex := High(FAnswers);
  end;
  FAnswers[mIndex].Project := AProject;
  FAnswers[mIndex].Stamp := FHost.Clock();
  FAnswers[mIndex].Value := AValue;
end;

function TAtlasTaskSetupOffer.Offered(const AProject: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AProject);
  if (mIndex >= 0) and (FHost.Clock() - FAnswers[mIndex].Stamp < cKeepMs) then
  begin
    Result := FAnswers[mIndex].Value;
    Exit;
  end;
  Result := FHost.Compute(AProject);
  Remember(AProject, Result);
end;

procedure TAtlasTaskSetupOffer.Forget;
begin
  FAnswers := nil;
end;

end.
