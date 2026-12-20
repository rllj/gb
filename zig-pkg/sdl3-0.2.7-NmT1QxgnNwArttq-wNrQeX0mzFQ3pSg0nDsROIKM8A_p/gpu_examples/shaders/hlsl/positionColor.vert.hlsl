struct Input
{
	float3 pos : TEXCOORD0;
	float4 color : TEXCOORD1;
};

struct Output
{
	float4 color : TEXCOORD0;
	float4 pos : SV_Position;
};

Output main(Input input)
{
	Output output;
	output.color = input.color;
	output.pos = float4(input.pos, 1.0f);
	return output;
}
