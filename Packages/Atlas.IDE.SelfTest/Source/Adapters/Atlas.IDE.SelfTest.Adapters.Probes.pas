/// <summary>Prüfpunkte der Module für den Selbsttest: findet den Prüfpunkt zu einer Kennung über die angemeldeten
/// Quellen.</summary>
/// <remarks>
/// Prüfpunkte der Module für den Selbsttest (#3638): Jedes Modul meldet seine Prüfpunkte als IAtlasSelfTestSource bei
/// der Registry an (Atlas.IDE.Base.Foundation.SelfTest). Hier wird der Prüfpunkt mit der Kennung gefunden, den ein
/// Szenario nennt. Die Quellen fragt die Suche bei jedem Zugriff neu, weil Module kommen und gehen dürfen (Regel 2):
/// ein entladenes Modul liefert nichts mehr. Ohne VCL und ohne IDE.</remarks>
unit Atlas.IDE.SelfTest.Adapters.Probes;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.SelfTest;

type
  /// <summary>Die Quellen der Prüfpunkte, die gerade angemeldet sind.</summary>
  TAtlasSelfTestSources = reference to function: TArray<IAtlasSelfTestSource>;

  TAtlasSelfTestProbeLookup = class
  private
    FSources: TAtlasSelfTestSources;
    /// <summary>Sucht den Prüfpunkt AId (ohne Groß- und Kleinschreibung) in allen Quellen; False, wenn keine Quelle ihn
    /// lesbar anbietet.</summary>
    function Find(const AId: string; out AProbe: TAtlasSelfTestProbe): Boolean;
  public
    /// <summary>ASources liefert bei jedem Zugriff die gerade angemeldeten Quellen der Prüfpunkte.</summary>
    constructor Create(const ASources: TAtlasSelfTestSources);
    destructor Destroy; override;
    /// <summary>Meldet ein laufendes Modul den Prüfpunkt AId (ohne Groß- und Kleinschreibung)?</summary>
    function Has(const AId: string): Boolean;
    /// <summary>Wert des Prüfpunkts AId mit Argument AArgument; „nicht bereit“ (Ready = False), wenn es ihn nicht
    /// gibt. Eine Ausnahme der Lesefunktion geht an den Aufrufer (sie bricht nur das Szenario ab). Gibt es die
    /// Kennung bei mehreren Modulen, zählt das erste.</summary>
    function Read(const AId, AArgument: string): TAtlasSelfTestValue;
  end;

implementation

{ TAtlasSelfTestProbeLookup }

constructor TAtlasSelfTestProbeLookup.Create(const ASources: TAtlasSelfTestSources);
begin
  inherited Create;
  FSources := ASources;
end;

destructor TAtlasSelfTestProbeLookup.Destroy;
begin
  FSources := nil;
  inherited Destroy;
end;

function TAtlasSelfTestProbeLookup.Find(const AId: string; out AProbe: TAtlasSelfTestProbe): Boolean;
var
  mSource: IAtlasSelfTestSource;
  mProbe: TAtlasSelfTestProbe;
begin
  Result := False;
  AProbe := Default(TAtlasSelfTestProbe);
  if not Assigned(FSources) then
  begin
    Exit;
  end;
  for mSource in FSources() do
  begin
    for mProbe in mSource.Probes do
    begin
      if SameText(mProbe.Id, AId) and Assigned(mProbe.Read) then
      begin
        AProbe := mProbe;
        Exit(True);
      end;
    end;
  end;
end;

function TAtlasSelfTestProbeLookup.Has(const AId: string): Boolean;
var
  mProbe: TAtlasSelfTestProbe;
begin
  Result := Find(AId, mProbe);
end;

function TAtlasSelfTestProbeLookup.Read(const AId, AArgument: string): TAtlasSelfTestValue;
var
  mProbe: TAtlasSelfTestProbe;
begin
  if Find(AId, mProbe) then
  begin
    Result := mProbe.Read(AArgument);
  end
  else
  begin
    Result := Default(TAtlasSelfTestValue);
  end;
end;

end.
