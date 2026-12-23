/// <summary>Zeile „Ähnlich“ des Dialogs „Issue anlegen“: Issues, die zum Entwurf passen könnten, zum
/// Anklicken.</summary>
/// <remarks>
/// Zeile „Ähnlich“ des Dialogs „Issue anlegen“ (#2643): höchstens drei Issues, die dieselbe Exception und denselben
/// eigenen Rahmen nennen, je eine Zeile „#812 Titel (open)“; ein Klick öffnet die Seite. Sie kommen nach, während der
/// Dialog schon bedienbar ist, und fehlen ohne Treffer (Höhe 0). Reine VCL; gesucht wird über Setup.OnSimilar.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueSimilar;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  TAtlasNewIssueSimilarRow = class(TPanel)
  private
    FIssues: TArray<TAtlasNewIssueSimilar>;
    FLines: TArray<TLabel>;
    FOnOpen: TProc<string>;
    /// <summary>Seite des angeklickten Issues öffnen.</summary>
    procedure LineClick(Sender: TObject);
    /// <summary>Beschriftung für AIssue ab ALeft in Zeile AIndex.</summary>
    function NewLine(AIndex, ALeft: Integer): TLabel;
  public
    destructor Destroy; override;
    /// <summary>AIssues übernehmen. Danach erst die Höhe (NeededHeight) setzen und dann Rebuild.</summary>
    procedure Accept(const AIssues: TArray<TAtlasNewIssueSimilar>);
    /// <summary>Je übernommenem Issue eine Zeile ab ALeft (skaliert) bauen. Der Bereich hat dabei schon seine Höhe:
    /// Rechte Anker gelten nicht, solange sie 0 ist.</summary>
    procedure Rebuild(ALeft: Integer);
    /// <summary>Höhe für die übernommenen Issues; 0 ohne.</summary>
    function NeededHeight: Integer;
    /// <summary>Zeilen, je Issue eine.</summary>
    property Lines: TArray<TLabel> read FLines;
    /// <summary>Öffnet eine Seite im Browser; nil = Zeilen ohne Klick.</summary>
    property OnOpen: TProc<string> read FOnOpen write FOnOpen;
  end;

implementation

uses
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.Vcl.Theme.Service;

const
  cGap = 8;
  cLineHeight = 20;
  cTop = 4;

{ TAtlasNewIssueSimilarRow }

destructor TAtlasNewIssueSimilarRow.Destroy;
begin
  FIssues := nil;
  FLines := nil;
  FOnOpen := nil;
  inherited Destroy;
end;

procedure TAtlasNewIssueSimilarRow.LineClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := (Sender as TLabel).Tag;
  if Assigned(FOnOpen) and (FIssues[mIndex].Page <> '') then
  begin
    FOnOpen(FIssues[mIndex].Page);
  end;
end;

function TAtlasNewIssueSimilarRow.NewLine(AIndex, ALeft: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.AutoSize := False;
  Result.ShowAccelChar := False;
  Result.EllipsisPosition := epEndEllipsis;
  Result.Parent := Self;
  Result.SetBounds(ALeft, ScaleValue(cTop + AIndex * cLineHeight), Width - ALeft - ScaleValue(cGap),
    ScaleValue(cLineHeight));
  Result.Anchors := [akLeft, akTop, akRight];
  Result.Caption := FIssues[AIndex].Text;
  Result.Hint := Result.Caption;
  Result.ShowHint := True;
  Result.Tag := AIndex;
  if Assigned(FOnOpen) and (FIssues[AIndex].Page <> '') then
  begin
    Result.Cursor := crHandPoint;
    TAtlasUiTheme.UseFontColor(Result, TColor(TAtlasUiTheme.Colors.Accent));
    Result.OnClick := LineClick;
  end;
end;

procedure TAtlasNewIssueSimilarRow.Accept(const AIssues: TArray<TAtlasNewIssueSimilar>);
begin
  FIssues := AIssues;
end;

procedure TAtlasNewIssueSimilarRow.Rebuild(ALeft: Integer);
var
  mCaption: TLabel;
  mIndex: Integer;
begin
  while ControlCount > 0 do
  begin
    Controls[0].Free;
  end;
  FLines := nil;
  SetLength(FLines, Length(FIssues));
  if Length(FIssues) = 0 then
  begin
    Exit;
  end;
  mCaption := TLabel.Create(Self);
  mCaption.Parent := Self;
  mCaption.Left := ScaleValue(cGap);
  mCaption.Top := ScaleValue(cTop);
  mCaption.Caption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueSimilar);
  for mIndex := 0 to High(FIssues) do
  begin
    FLines[mIndex] := NewLine(mIndex, ALeft);
  end;
end;

function TAtlasNewIssueSimilarRow.NeededHeight: Integer;
begin
  Result := 0;
  if Length(FIssues) > 0 then
  begin
    Result := ScaleValue(cTop + Length(FIssues) * cLineHeight);
  end;
end;

end.
