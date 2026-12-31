/// <summary>Stellt die Rechnungen und Lernzähler der gelernten Vorschläge als IAtlasLearnedRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions und die Lernzähler aus
/// Atlas.IDE.Editor.Typing.Internals.LearnedUsage als IAtlasLearnedRules für den Editorteil bereit (#1890); die
/// Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Typing.Hosting.LearnedSuggestions.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.Learned;

interface

uses
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.Learned;

type
  TAtlasLearnedRules = class(TInterfacedObject, IAtlasLearnedRules)
  public
    /// <inheritdoc/>
    function NewUsage: IAtlasLearnedUsage;
    /// <inheritdoc/>
    function ListArguments(const AUri: string): string;
    /// <inheritdoc/>
    function ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasLearnedRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions,
  Atlas.IDE.Editor.Typing.Internals.LearnedUsage;

type
  /// <summary>Lernzähler als Vertrag; gibt sie mit dem letzten Verweis frei.</summary>
  TUsageHandle = class(TInterfacedObject, IAtlasLearnedUsage)
  private
    FUsage: TAtlasLearnedUsage;
  public
    constructor Create;
    destructor Destroy; override;
    procedure SetGroup(const AGroup: string);
    procedure Accepted(const AId: string);
    procedure Rejected(const AId: string);
    procedure SetOff(const AId: string; AOff: Boolean);
    procedure Forget(const AId: string);
    procedure Counts(const AId: string; out AAccepted, ARejected: Integer);
    procedure Clear;
    procedure MarkSaved;
    function IsOff(const AId: string): Boolean;
    function AdjustList(AFromUsage: Boolean): TArray<TAtlasLearnedAdjust>;
    function FromJson(const AText: string): Boolean;
    function ToJson: string;
    function Changed: Boolean;
  end;

{ TUsageHandle }

constructor TUsageHandle.Create;
begin
  inherited Create;
  FUsage := TAtlasLearnedUsage.Create;
end;

destructor TUsageHandle.Destroy;
begin
  FUsage.Free;
  inherited Destroy;
end;

procedure TUsageHandle.SetGroup(const AGroup: string);
begin
  FUsage.SetGroup(AGroup);
end;

procedure TUsageHandle.Accepted(const AId: string);
begin
  FUsage.Accepted(AId);
end;

procedure TUsageHandle.Rejected(const AId: string);
begin
  FUsage.Rejected(AId);
end;

procedure TUsageHandle.SetOff(const AId: string; AOff: Boolean);
begin
  FUsage.SetOff(AId, AOff);
end;

procedure TUsageHandle.Forget(const AId: string);
begin
  FUsage.Forget(AId);
end;

procedure TUsageHandle.Counts(const AId: string; out AAccepted, ARejected: Integer);
begin
  FUsage.Counts(AId, AAccepted, ARejected);
end;

procedure TUsageHandle.Clear;
begin
  FUsage.Clear;
end;

procedure TUsageHandle.MarkSaved;
begin
  FUsage.MarkSaved;
end;

function TUsageHandle.IsOff(const AId: string): Boolean;
begin
  Result := FUsage.IsOff(AId);
end;

function TUsageHandle.AdjustList(AFromUsage: Boolean): TArray<TAtlasLearnedAdjust>;
begin
  Result := FUsage.AdjustList(AFromUsage);
end;

function TUsageHandle.FromJson(const AText: string): Boolean;
begin
  Result := FUsage.FromJson(AText);
end;

function TUsageHandle.ToJson: string;
begin
  Result := FUsage.ToJson;
end;

function TUsageHandle.Changed: Boolean;
begin
  Result := FUsage.Changed;
end;

{ TAtlasLearnedRules }

class function TAtlasLearnedRules.New: IAtlasLearnedRules;
begin
  Result := TAtlasLearnedRules.Create;
end;

function TAtlasLearnedRules.NewUsage: IAtlasLearnedUsage;
begin
  Result := TUsageHandle.Create;
end;

function TAtlasLearnedRules.ListArguments(const AUri: string): string;
begin
  Result := TAtlasLearnedSuggestions.ListArguments(AUri);
end;

function TAtlasLearnedRules.ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
begin
  Result := TAtlasLearnedSuggestions.ReadList(AValue);
end;

end.
