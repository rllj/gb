cbuffer UniformBlock : register(b0, space1)
{
	float4x4 matrix_transform : packoffset(c0);
};

struct Input
{
	float4 pos : TEXCOORD0;
	float2 tex_coord : TEXCOORD1;
	float4 color : TEXCOORD2;
};

struct Output
{
	float2 tex_coord : TEXCOORD0;
	float4 color : TEXCOORD1;
	float4 pos : SV_Position;
};

Output main(Input input)
{
	Output output;
	output.tex_coord = input.tex_coord;
	output.color = input.color;
	output.pos = mul(matrix_transform, input.pos);
	return output;
}
