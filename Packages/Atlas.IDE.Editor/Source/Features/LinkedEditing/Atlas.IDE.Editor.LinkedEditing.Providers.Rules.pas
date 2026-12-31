/// <summary>Rechnungen und Sitzung von „Bezeichner live mitziehen“ als IAtlasLinkedEditingRules.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.LinkedEditing.Internals.Ranges und .Keys und die Sitzung
/// (Atlas.IDE.Editor.LinkedEditing.Internals.Session) als IAtlasLinkedEditingRules bzw. IAtlasLinkedSession für den
/// Editorteil bereit (#658); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.LinkedEditing.Hosting.Editor.</remarks>
unit Atlas.IDE.Editor.LinkedEditing.Providers.Rules;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.LinkedEditing.Contract;

type
  TAtlasLinkedEditingRules = class(TInterfacedObject, IAtlasLinkedEditingRules)
  public
    /// <inheritdoc/>
    function FromJson(const AValue: TJSONValue; out ARanges: TAtlasLinkedRanges;
      out AConflicts: TAtlasLinkedConflicts): Boolean;
    /// <inheritdoc/>
    function IndexAt(const ARanges: TAtlasLinkedRanges; ALine, ACharacter: Integer): Integer;
    /// <inheritdoc/>
    function KeyStep(AKey: Word; AModified, AActive, AProblem: Boolean): TAtlasLinkedKeyStep;
    /// <inheritdoc/>
    function CharStep(ATyped: Char; AHighPending: Boolean): TAtlasLinkedCharStep;
    /// <inheritdoc/>
    function NewSession(const AOnRefresh, AOnFinish: TProc): IAtlasLinkedSession;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasLinkedEditingRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.LinkedEditing.Internals.Ranges,
  Atlas.IDE.Editor.LinkedEditing.Internals.Keys,
  Atlas.IDE.Editor.LinkedEditing.Internals.Session,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Sitzung als Vertrag; besitzt die Sitzung der Root.</summary>
  TSessionHandle = class(TInterfacedObject, IAtlasLinkedSession)
  private
    FSession: TAtlasLinkedSession;
  public
    constructor Create(const AOnRefresh, AOnFinish: TProc);
    destructor Destroy; override;
    function Active: Boolean;
    function FileName: string;
    function PrimaryRange: TAtlasLinkedRange;
    function PrimaryName: string;
    function Lines: TArray<string>;
    function Ranges: TAtlasLinkedRanges;
    function Start(const ASurface: IAtlasEditSurface; const AFileName, AText: string;
      const ARanges: TAtlasLinkedRanges; const AConflicts: TAtlasLinkedConflicts): Boolean;
    function Key(const ASurface: IAtlasEditSurface; AKind: TAtlasLinkedKey; const AInsert: string): Boolean;
    procedure Check(const ASurface: IAtlasEditSurface);
    procedure BufferChanged;
    procedure Restore;
    procedure Finish;
    function Problem: TAtlasLinkedProblem;
    function Detail: string;
    function Writing: Boolean;
  end;

{ TSessionHandle }

constructor TSessionHandle.Create(const AOnRefresh, AOnFinish: TProc);
begin
  inherited Create;
  FSession := TAtlasLinkedSession.Create(AOnRefresh, AOnFinish);
end;

destructor TSessionHandle.Destroy;
begin
  FreeAndNil(FSession);
  inherited;
end;

function TSessionHandle.Active: Boolean;
begin
  Result := FSession.Active;
end;

function TSessionHandle.FileName: string;
begin
  Result := FSession.FileName;
end;

function TSessionHandle.PrimaryRange: TAtlasLinkedRange;
begin
  Result := FSession.PrimaryRange;
end;

function TSessionHandle.PrimaryName: string;
begin
  Result := FSession.PrimaryName;
end;

function TSessionHandle.Lines: TArray<string>;
begin
  Result := FSession.Lines;
end;

function TSessionHandle.Ranges: TAtlasLinkedRanges;
begin
  Result := FSession.Ranges;
end;

function TSessionHandle.Start(const ASurface: IAtlasEditSurface; const AFileName, AText: string;
  const ARanges: TAtlasLinkedRanges; const AConflicts: TAtlasLinkedConflicts): Boolean;
begin
  Result := FSession.Start(ASurface, AFileName, AText, ARanges, AConflicts);
end;

function TSessionHandle.Key(const ASurface: IAtlasEditSurface; AKind: TAtlasLinkedKey;
  const AInsert: string): Boolean;
begin
  Result := FSession.Key(ASurface, AKind, AInsert);
end;

procedure TSessionHandle.Check(const ASurface: IAtlasEditSurface);
begin
  FSession.Check(ASurface);
end;

procedure TSessionHandle.BufferChanged;
begin
  FSession.BufferChanged;
end;

procedure TSessionHandle.Restore;
begin
  FSession.Restore;
end;

procedure TSessionHandle.Finish;
begin
  FSession.Finish;
end;

function TSessionHandle.Problem: TAtlasLinkedProblem;
begin
  Result := FSession.Problem;
end;

function TSessionHandle.Detail: string;
begin
  Result := FSession.Detail;
end;

function TSessionHandle.Writing: Boolean;
begin
  Result := FSession.Writing;
end;

{ TAtlasLinkedEditingRules }

class function TAtlasLinkedEditingRules.New: IAtlasLinkedEditingRules;
begin
  Result := TAtlasLinkedEditingRules.Create;
end;

function TAtlasLinkedEditingRules.FromJson(const AValue: TJSONValue; out ARanges: TAtlasLinkedRanges;
  out AConflicts: TAtlasLinkedConflicts): Boolean;
begin
  Result := TAtlasLinkedEditing.FromJson(AValue, ARanges, AConflicts);
end;

function TAtlasLinkedEditingRules.IndexAt(const ARanges: TAtlasLinkedRanges; ALine, ACharacter: Integer): Integer;
begin
  Result := TAtlasLinkedEditing.IndexAt(ARanges, ALine, ACharacter);
end;

function TAtlasLinkedEditingRules.KeyStep(AKey: Word; AModified, AActive, AProblem: Boolean): TAtlasLinkedKeyStep;
begin
  Result := TAtlasLinkedKeys.KeyStep(AKey, AModified, AActive, AProblem);
end;

function TAtlasLinkedEditingRules.CharStep(ATyped: Char; AHighPending: Boolean): TAtlasLinkedCharStep;
begin
  Result := TAtlasLinkedKeys.CharStep(ATyped, AHighPending);
end;

function TAtlasLinkedEditingRules.NewSession(const AOnRefresh, AOnFinish: TProc): IAtlasLinkedSession;
begin
  Result := TSessionHandle.Create(AOnRefresh, AOnFinish);
end;

end.
