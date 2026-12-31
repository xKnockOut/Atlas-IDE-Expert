/// <summary>Liste der Anfragen, die der Server nach wiederholten Abstürzen gerade überspringt (#1355).</summary>
/// <remarks>
/// Beginn und Ende meldet der Server mit atlas/crashSkip (gelesen in Atlas.IDE.Base.Core.Session.CrashCases);
/// Statusleiste und Prüffenster zeigen die Liste.</remarks>
unit Atlas.IDE.Base.Core.Session.CrashSkips;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Base.Core.Session.CrashCases;

type
  /// <summary>Gerade übersprungene Anfragen je (Methode, Uri); nur im Hauptthread.</summary>
  TAtlasCrashSkips = class
  private
    FItems: TList<TAtlasCrashSkip>;
    /// <summary>Index des Eintrags zu Methode AMethod und Uri AUri (Uri ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AMethod, AUri: string): Integer;
  public
    /// <summary>Leere Liste.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Beginn bzw. Ende übernehmen; True, wenn sich die Liste geändert hat.</summary>
    function Apply(const ASkip: TAtlasCrashSkip): Boolean;
    /// <summary>Vergisst alle Einträge.</summary>
    procedure Clear;
    /// <summary>Zahl der übersprungenen Anfragen.</summary>
    function Count: Integer;
    /// <summary>Die übersprungenen Anfragen.</summary>
    function Items: TArray<TAtlasCrashSkip>;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasCrashSkips }

constructor TAtlasCrashSkips.Create;
begin
  inherited Create;
  FItems := TList<TAtlasCrashSkip>.Create;
end;

destructor TAtlasCrashSkips.Destroy;
begin
  FItems.Free;
  inherited;
end;

function TAtlasCrashSkips.IndexOf(const AMethod, AUri: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to FItems.Count - 1 do
  begin
    if (FItems[mIndex].Method = AMethod) and SameText(FItems[mIndex].Uri, AUri) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasCrashSkips.Apply(const ASkip: TAtlasCrashSkip): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(ASkip.Method, ASkip.Uri);
  if ASkip.Active then
  begin
    if mIndex >= 0 then
    begin
      FItems[mIndex] := ASkip;
    end
    else
    begin
      FItems.Add(ASkip);
    end;
    Result := True;
  end
  else
  begin
    Result := mIndex >= 0;
    if Result then
    begin
      FItems.Delete(mIndex);
    end;
  end;
end;

procedure TAtlasCrashSkips.Clear;
begin
  FItems.Clear;
end;

function TAtlasCrashSkips.Count: Integer;
begin
  Result := FItems.Count;
end;

function TAtlasCrashSkips.Items: TArray<TAtlasCrashSkip>;
begin
  Result := FItems.ToArray;
end;

end.
