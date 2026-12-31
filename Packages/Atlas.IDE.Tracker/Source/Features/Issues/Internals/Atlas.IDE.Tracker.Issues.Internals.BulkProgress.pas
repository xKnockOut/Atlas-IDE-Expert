/// <summary>Stand eines laufenden Befehls auf mehrere Issues (#3804), für den Fall, dass er mittendrin endet.
/// </summary>
/// <remarks>
/// Der Arbeiter-Thread trägt ein, was er beginnt und was herauskommt; der
/// Hauptthread liest es, wenn das Modul geht und er nicht länger warten kann.
/// Ein begonnenes Issue ohne Ergebnis ist dann unklar: Ob die Anfrage noch
/// gewirkt hat, weiß nur der Tracker.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BulkProgress;

interface

uses
  System.SyncObjs,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands;

type
  /// <summary>Begonnene Issues und ihre Ergebnisse; aus jedem Thread.</summary>
  TAtlasBulkProgress = class
  private
    /// <summary>Schützt die übrigen Felder.</summary>
    FLock: TCriticalSection;
    /// <summary>Alle Issues des Laufs in seiner Reihenfolge.</summary>
    FItems: TArray<TAtlasBulkItem>;
    /// <summary>So viele sind begonnen.</summary>
    FBegun: Integer;
    /// <summary>Es soll kein weiteres beginnen.</summary>
    FHalted: Boolean;
  public
    /// <summary>Leerer Stand.</summary>
    constructor Create;
    /// <summary>Gibt die Sperre frei.</summary>
    destructor Destroy; override;
    /// <summary>Neuer Lauf über AKeys; der alte ist vergessen.</summary>
    procedure Start(const AKeys: TArray<string>);
    /// <summary>Beginnt das nächste Issue; False nach Halt und am Ende.</summary>
    function Next: Boolean;
    /// <summary>Das Issue an der Stelle AIndex hat das Ergebnis AItem.</summary>
    procedure Take(AIndex: Integer; const AItem: TAtlasBulkItem);
    /// <summary>Danach beginnt kein weiteres Issue.</summary>
    procedure Halt;
    /// <summary>Was über jedes Issue bekannt ist, als eigene Kopie; ein begonnenes ohne Ergebnis ist unklar.
    /// </summary>
    function Items: TArray<TAtlasBulkItem>;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract;

{ TAtlasBulkProgress }

constructor TAtlasBulkProgress.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasBulkProgress.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasBulkProgress.Start(const AKeys: TArray<string>);
var
  mItems: TArray<TAtlasBulkItem>;
  mIndex: Integer;
begin
  mItems := nil;
  SetLength(mItems, Length(AKeys));
  for mIndex := 0 to High(AKeys) do
  begin
    mItems[mIndex] := TAtlasBulkItem.Create(AKeys[mIndex]);
  end;
  FLock.Enter;
  try
    FItems := mItems;
    FBegun := 0;
    FHalted := False;
  finally
    FLock.Leave;
  end;
end;

function TAtlasBulkProgress.Next: Boolean;
begin
  FLock.Enter;
  try
    Result := not FHalted and (FBegun < Length(FItems));
    if Result then
    begin
      Inc(FBegun);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasBulkProgress.Take(AIndex: Integer; const AItem: TAtlasBulkItem);
begin
  FLock.Enter;
  try
    FItems[AIndex] := AItem;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasBulkProgress.Halt;
begin
  FLock.Enter;
  try
    FHalted := True;
  finally
    FLock.Leave;
  end;
end;

function TAtlasBulkProgress.Items: TArray<TAtlasBulkItem>;
var
  mIndex: Integer;
begin
  FLock.Enter;
  try
    Result := Copy(FItems);
    for mIndex := 0 to FBegun - 1 do
    begin
      if Result[mIndex].Outcome = TAtlasBulkOutcome.Open then
      begin
        Result[mIndex] := TAtlasBulkItem.Sent(Result[mIndex].Key,
          TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''));
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

end.
